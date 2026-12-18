"""Strona „Mody”: instalacja z archiwów (ZIP/7z), włączanie, kolejność, zależności, konflikty, usuwanie,
przebudowa tylko zmienionych zasobów (przyrostowa konwersja nakładki profilu)."""

from __future__ import annotations

from PySide6.QtCore import Qt
from PySide6.QtGui import QColor
from PySide6.QtWidgets import (QFileDialog, QHBoxLayout, QLabel, QListWidget, QListWidgetItem, QPlainTextEdit,
                               QPushButton, QSplitter, QVBoxLayout, QWidget)

from mwcore.archive import ArchiveError
from mwcore.mods import UNSUPPORTED, ModError, blocking_features

from . import theme
from .art import serif_font
from .i18n import tr


class ModsPage(QWidget):
    def __init__(self, win):
        super().__init__()
        self.win = win
        lay = QVBoxLayout(self)
        lay.setContentsMargins(14, 10, 14, 10)
        top = QHBoxLayout()
        self.title = QLabel(tr("Mody"))
        self.title.setFont(serif_font(24))
        self.title.setProperty("class", "cardtitle")
        top.addWidget(self.title, 1)
        lay.addLayout(top)
        sp = QSplitter(Qt.Vertical)
        self.list = QListWidget()
        self.list.itemChanged.connect(self._toggled)
        self.list.currentRowChanged.connect(lambda _r: self._details())
        sp.addWidget(self.list)
        # etap 11: pluginy w kolejności ładowania – włączanie pojedynczych wtyczek (warianty modów) i kolejność
        pw = QWidget()
        pl = QVBoxLayout(pw)
        pl.setContentsMargins(0, 0, 0, 0)
        pl.addWidget(QLabel(tr('Pluginy w kolejności ładowania (odznacz warianty, których nie używasz)')))
        self.plugins = QListWidget()
        self.plugins.itemChanged.connect(self._plugin_toggled)
        pl.addWidget(self.plugins, 1)
        prow = QHBoxLayout()
        for text, fn, tip in (("▲", lambda: self._move_plugin(-1), tr('Plugin wcześniej w kolejności ładowania')),
                              ("▼", lambda: self._move_plugin(1), tr('Plugin później w kolejności ładowania (wygrywa)')),
                              (tr('Sortuj wg zależności'), self.sort_plugins,
                               tr('Kolejność domyślna: mastery przed wtyczkami, każdy plugin za swoimi masterami'))):
            b = QPushButton(text)
            b.setToolTip(tip)
            b.clicked.connect(fn)
            prow.addWidget(b)
        prow.addStretch(1)
        pl.addLayout(prow)
        sp.addWidget(pw)
        iw = QWidget()
        il = QVBoxLayout(iw)
        il.setContentsMargins(0, 0, 0, 0)
        self.info = QPlainTextEdit()
        self.info.setReadOnly(True)
        il.addWidget(self.info, 1)
        # etap 11: mody wielofolderowe („00 Core”, „01 Opcja …”) – wybór folderów dodatkowych
        self.roots_label = QLabel(tr('Foldery dodatkowe moda (ładowane za folderem głównym):'))
        self.roots = QListWidget()
        self.roots.setMaximumHeight(110)
        self.roots.itemChanged.connect(self._root_toggled)
        il.addWidget(self.roots_label)
        il.addWidget(self.roots)
        self.roots_label.hide()
        self.roots.hide()
        # etap 11: mod wymagający mechanizmów, których port nie wykonuje (Lua OpenMW, MWSE, MGE XE) – zablokowany;
        # włączenie tylko po świadomej zgodzie (potwierdzenie z opisem ryzyka), cofanej tym samym przyciskiem
        self.allow_btn = QPushButton("")
        self.allow_btn.clicked.connect(self.toggle_allow_unsupported)
        self.allow_btn.hide()
        il.addWidget(self.allow_btn)
        sp.addWidget(iw)
        sp.setSizes([150, 150, 100])
        lay.addWidget(sp, 1)
        row = QHBoxLayout()
        for text, fn, tip in ((tr("Instaluj…"), self.install_dialog, tr('Zainstaluj mod z archiwum ZIP lub 7z')),
                              ("▲", self.up, tr('Wyżej w kolejności (ładowany wcześniej)')),
                              ("▼", self.down, tr('Niżej w kolejności (wygrywa konflikty)')),
                              (tr('Usuń z profilu'), self.remove_from_profile, tr('Mod zostaje na dysku')),
                              (tr("Odinstaluj"), self.uninstall, tr('Usuń mod z dysku (z potwierdzeniem)')),
                              (tr("Zastosuj"), self.apply, tr('Przebuduj tylko zasoby zmienione przez mody'))):
            b = QPushButton(text)
            b.setToolTip(tip)
            b.clicked.connect(fn)
            row.addWidget(b)
        lay.addLayout(row)
        self.status = QLabel("")
        self.status.setWordWrap(True)
        lay.addWidget(self.status)
        self._loading = False

    # --- model ------------------------------------------------------------------------------------
    def _profile_mods(self) -> list[dict]:
        p = self.win.core.profile
        known = {m.id for m in self.win.core.mods.list()}
        mods = [m for m in p.mods if m["id"] in known or True]
        ids = {m["id"] for m in mods}
        for m in self.win.core.mods.list():  # zainstalowane, ale jeszcze nie w profilu → na końcu, wyłączone
            if m.id not in ids:
                mods.append({"id": m.id, "enabled": False})
        return mods

    def _save(self, mods: list[dict]):
        p = self.win.core.profile
        p.mods = mods
        self.win.core.profiles.save(p)

    def refresh(self):
        self._loading = True
        self.title.setText(f"{tr('Mody')} — {self.win.core.profile.display_name}")
        cur = self.list.currentRow()
        self.list.clear()
        store = self.win.core.mods
        for m in self._profile_mods():
            info = store.get(m["id"])
            label = info.name if info else tr('{v} (brak w magazynie!)', v=m['id'])
            extra = ", ".join(p["file"] for p in info.plugins) if info and info.plugins else tr('tylko zasoby')
            it = QListWidgetItem(f"{label}   —   {extra}")
            it.setData(Qt.UserRole, m["id"])
            it.setFlags(it.flags() | Qt.ItemIsUserCheckable)
            it.setCheckState(Qt.Checked if m.get("enabled") else Qt.Unchecked)
            if info is None:
                it.setForeground(Qt.red)
            elif blocking_features(info, store) and not info.allow_unsupported:
                it.setText(it.text() + tr(' [zablokowany]'))
                it.setForeground(QColor(theme.WARN))
                it.setToolTip(tr('Mod wymaga mechanizmów, których port nie wykonuje – nie zostanie użyty (szczegóły po prawej).'))
            self.list.addItem(it)
        self._loading = False
        if self.list.count():
            self.list.setCurrentRow(max(0, min(cur, self.list.count() - 1)))
        self._summary()

    def _current_ids(self) -> list[dict]:
        prev = {m["id"]: m for m in self.win.core.profile.mods}
        out = []
        for i in range(self.list.count()):
            it = self.list.item(i)
            mid = it.data(Qt.UserRole)
            out.append({**prev.get(mid, {}), "id": mid, "enabled": it.checkState() == Qt.Checked})
        return out

    # --- pluginy (etap 11) --------------------------------------------------------------------------
    def _fill_plugins(self, res):
        self._loading = True
        cur = self.plugins.currentRow()
        self.plugins.clear()
        for e in (res.entries if res else []):
            label = e["file"] + (f"   [{e['mod']}]" if e["mod"] else tr('   [gra]'))
            if e.get("groundcover"):
                label += tr('   (roślinność)')
            it = QListWidgetItem(label)
            it.setData(Qt.UserRole, e["file"])
            if e["mod"]:
                it.setFlags(it.flags() | Qt.ItemIsUserCheckable)
                it.setCheckState(Qt.Checked if e["enabled"] else Qt.Unchecked)
            else:                              # pliki gry – zawsze włączone (gra bez modów musi działać)
                it.setFlags(it.flags() & ~Qt.ItemIsUserCheckable)
                it.setForeground(Qt.gray)
            self.plugins.addItem(it)
        self._loading = False
        if self.plugins.count():
            self.plugins.setCurrentRow(max(0, min(cur, self.plugins.count() - 1)))

    def _plugin_names(self) -> list[str]:
        return [self.plugins.item(i).data(Qt.UserRole) for i in range(self.plugins.count())]

    def _plugin_toggled(self, it):
        if self._loading or not (it.flags() & Qt.ItemIsUserCheckable):
            return
        p = self.win.core.profile
        name = it.data(Qt.UserRole)
        dis = [d for d in p.disabled_plugins if d.lower() != name.lower()]
        if it.checkState() != Qt.Checked:
            dis.append(name)
        p.disabled_plugins = dis
        self.win.core.profiles.save(p)
        self._summary()

    def _move_plugin(self, d):
        r = self.plugins.currentRow()
        names = self._plugin_names()
        if 0 <= r < len(names) and 0 <= r + d < len(names):
            names[r], names[r + d] = names[r + d], names[r]
            p = self.win.core.profile
            p.plugin_order = names
            self.win.core.profiles.save(p)
            self._summary()
            self.plugins.setCurrentRow(self._plugin_names().index(names[r + d]))

    def sort_plugins(self):
        p = self.win.core.profile
        p.plugin_order = []
        self.win.core.profiles.save(p)
        self._summary()

    def _toggled(self, _it):
        if not self._loading:
            self._save(self._current_ids())
            self._summary()

    def _summary(self):
        res = self.win.core.resolution(with_conflicts=True)
        if res is None:
            self.status.setText(tr('Najpierw wskaż instalację Morrowinda (Konwersja).'))
            return
        parts = [tr('Kolejność pluginów: {join}', join=', '.join(res.content))]
        if res.order_fixed:
            parts.append(tr("<span style='color:%s'>Przesunięte za swoje mastery: %s</span>") % (
                theme.WARN, ", ".join(res.order_fixed)))
        if res.blocked:
            parts.append(tr("<span style='color:%s'>Zablokowane mody (nie zostaną użyte): %s</span>") % (
                theme.ERR, "; ".join(f"{b['name']}: {', '.join(tr(UNSUPPORTED[f]) for f in b['features'])}"
                                     for b in res.blocked)))
        if res.unsupported:
            parts.append(tr("<span style='color:%s'>Pomijane części modów: %s</span>") % (
                theme.WARN, "; ".join(f"{u['mod']}: {tr(u['detail'])}" for u in res.unsupported)))
        if res.missing_masters:
            parts.append(tr("<span style='color:%s'>Brakujące zależności: %s</span>") % (
                theme.ERR, "; ".join(f"{m['plugin']} → {', '.join(m['missing'])}" for m in res.missing_masters)))
        if res.missing_mods:
            parts.append(tr("<span style='color:%s'>Brak modów: %s</span>") % (theme.ERR, ", ".join(res.missing_mods)))
        mod_conf = [c for c in res.conflicts if len([p for p in c["providers"] if p != tr('(gra)')]) > 1]
        parts.append(tr('Konflikty plików: {v} (między modami: {v2}) – wygrywa mod niżej na liście', v=len(res.conflicts), v2=len(mod_conf)))
        self.status.setText("<br>".join(parts))
        self.last_resolution = res
        self._fill_plugins(res)

    def _fill_roots(self, m):
        self._loading = True
        self.roots.clear()
        for a in (m.alt_roots if m else []):
            it = QListWidgetItem(a["root"].split("/", 1)[-1] + "   " + ", ".join(p["file"] for p in a.get("plugins", [])))
            it.setData(Qt.UserRole, a["root"])
            it.setFlags(it.flags() | Qt.ItemIsUserCheckable)
            it.setCheckState(Qt.Checked if a["root"] in m.extra_roots else Qt.Unchecked)
            self.roots.addItem(it)
        vis = bool(m and m.alt_roots)
        self.roots.setVisible(vis)
        self.roots_label.setVisible(vis)
        self._loading = False

    def _root_toggled(self, _it):
        if self._loading:
            return
        it = self.list.currentItem()
        if it is None:
            return
        sel = [self.roots.item(i).data(Qt.UserRole) for i in range(self.roots.count())
               if self.roots.item(i).checkState() == Qt.Checked]
        try:
            self.win.core.mods.select_roots(it.data(Qt.UserRole), sel)
        except ModError as e:
            self.win.message(tr('Mody'), str(e), "error")
        self._summary()
        self._details()

    def _details(self):
        it = self.list.currentItem()
        if it is None:
            self.info.setPlainText("")
            self._fill_roots(None)
            return
        m = self.win.core.mods.get(it.data(Qt.UserRole))
        self._fill_roots(m)
        blk = blocking_features(m, self.win.core.mods) if m else {}
        self.allow_btn.setVisible(bool(blk))
        if blk:
            self.allow_btn.setText(tr('Cofnij zgodę na mod z nieobsługiwanymi mechanizmami') if m.allow_unsupported
                                   else tr('Zezwól mimo nieobsługiwanych mechanizmów…'))
        if m is None:
            self.info.setPlainText(tr('Mod nie jest zainstalowany – usuń go z profilu.'))
            return
        lines = [f"{m.name}  [{m.id}]", tr('Archiwum: {archive_name}  (SHA-256 {v}…)', archive_name=m.archive_name, v=m.archive_sha256[:16]),
                 tr('Plików: {files}, katalog danych: {data_root}', files=m.files, data_root=m.data_root)]
        feats: dict = {}
        for _root, plugins, _ar, features in self.win.core.mods.layers(m):
            for p in plugins:
                lines.append(tr('Plugin {v} – wymaga: {v2}', v=p['file'], v2=', '.join(p['masters']) or '—'))
            for k, v in features.items():
                feats[k] = feats.get(k, 0) + (v if isinstance(v, int) else len(v))
        if blk:
            lines.insert(1, tr('ZABLOKOWANY: wymaga mechanizmów, których port nie wykonuje – pluginy i zasoby moda nie są '
                               'używane, bo bez nich mod może zmienić rozgrywkę (np. zerować mnożniki awansu).')
                         if not m.allow_unsupported else
                         tr('Włączony mimo nieobsługiwanych mechanizmów (zgoda użytkownika) – działa tylko część bez skryptów.'))
        for feat, val in feats.items():
            if feat in UNSUPPORTED:
                lines.append(tr('Nieobsługiwane: {v}', v=tr(UNSUPPORTED[feat])))
            elif feat == "additional_animations":
                lines.append(tr('Dodatkowe animacje (animations/): {v} plików', v=val))
        res = getattr(self, "last_resolution", None)
        if res:
            mine = [c for c in res.conflicts if m.id in c["providers"]]
            if mine:
                lines.append(tr('Konflikty ({v}):', v=len(mine)))
                for c in mine[:15]:
                    lines.append(tr('  {v}: {join} (wygrywa {v2})', v=c['file'], join=' → '.join(c['providers']), v2=c['winner']))
        self.info.setPlainText("\n".join(lines))

    # --- akcje -----------------------------------------------------------------------------------
    def toggle_allow_unsupported(self) -> bool:
        it = self.list.currentItem()
        m = self.win.core.mods.get(it.data(Qt.UserRole)) if it else None
        if m is None:
            return False
        blk = blocking_features(m, self.win.core.mods)
        if not blk:
            return False
        if not m.allow_unsupported:
            reasons = "\n".join("• " + tr(UNSUPPORTED[f]) for f in blk)
            if not self.win.confirm(tr('Mod z nieobsługiwanymi mechanizmami'), tr(
                    '„{name}” wymaga:\n{reasons}\n\nPort wczyta tylko pluginy i zasoby moda. Jeżeli pluginy zakładają '
                    'działanie skryptów, rozgrywka może się zmienić na gorsze (np. rozwój postaci) – także w zapisach '
                    'gry wykonanych z tym modem. Włączyć mimo to?', name=m.name, reasons=reasons)):
                return False
        self.win.core.mods.set_allow_unsupported(m.id, not m.allow_unsupported)
        self.win.core.activity.add("warn", 'Mod „{name}”: zgoda na nieobsługiwane mechanizmy: {v}', name=m.name,
                                   v=tr('tak') if not m.allow_unsupported else tr('nie'))
        self.refresh()
        return True

    def install_archive(self, path: str) -> bool:
        try:
            m = self.win.core.mods.install(path)
        except (ArchiveError, ModError, OSError) as e:
            self.win.message(tr('Instalacja moda'), tr('Nie zainstalowano: {e}', e=e), "error")
            return False
        mods = self._current_ids() + [{"id": m.id, "enabled": True}]
        self._save([x for i, x in enumerate(mods) if x["id"] not in {y["id"] for y in mods[:i]}])
        self.refresh()
        self.win.last_message = tr('zainstalowano {id}', id=m.id)
        self.win.core.activity.add("ok", 'Zainstalowano mod „{name}”', name=m.name)
        self.status.setText(self.status.text() + tr('<br>Zainstalowano „{name}”. Kliknij „Zastosuj”, aby przekonwertować tylko zmienione zasoby.', name=m.name))
        return True

    def install_dialog(self):
        f, _ = QFileDialog.getOpenFileName(self, tr('Archiwum moda'), "", tr('Archiwa (*.zip *.7z)'))
        if f:
            self.install_archive(f)

    def _move(self, d):
        r = self.list.currentRow()
        mods = self._current_ids()
        if 0 <= r < len(mods) and 0 <= r + d < len(mods):
            mods[r], mods[r + d] = mods[r + d], mods[r]
            self._save(mods)
            self.refresh()
            self.list.setCurrentRow(r + d)

    def up(self):
        self._move(-1)

    def down(self):
        self._move(1)

    def remove_from_profile(self):
        it = self.list.currentItem()
        if it:
            mid = it.data(Qt.UserRole)
            self._save([m for m in self._current_ids() if m["id"] != mid])
            # mod zainstalowany wróci na listę jako wyłączony – usunięty z kolejności profilu
            p = self.win.core.profile
            p.mods = [m for m in p.mods if m["id"] != mid]
            self.win.core.profiles.save(p)
            self.refresh()

    def uninstall(self):
        it = self.list.currentItem()
        if not it:
            return
        mid = it.data(Qt.UserRole)
        if not self.win.confirm(tr("Odinstaluj mod"), tr('Usunąć mod „{mid}” z dysku? Inne profile, które go używają, zgłoszą brak moda.', mid=mid)):
            return
        try:
            self.win.core.mods.remove(mid)
            self.win.core.activity.add("info", 'Odinstalowano mod „{mid}”', mid=mid)
        except ModError as e:
            self.win.message(tr('Mody'), str(e), "warn")
        self.refresh()

    def apply(self):
        self.win.show_page("conversion")
        self.win.pages["conversion"].start()
