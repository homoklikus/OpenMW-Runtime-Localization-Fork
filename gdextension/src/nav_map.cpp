// Wyszukiwanie ścieżki i wygładzanie na podstawie modules/navigation_3d/3d/nav_mesh_queries_3d.cpp (Godot 4.8, MIT,
// Copyright (c) 2014-present Godot Engine contributors, (c) 2007-2014 Juan Linietsky, Ariel Manzur) – docs/LICENCJE.md.
#include "nav_map.h"

#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>

#include <algorithm>
#include <cfloat>
#include <cmath>

using namespace godot;
namespace mwgodot {

namespace {
constexpr int MAX_POLYGONS = 4096; // NavigationDefaults3D::path_search_max_polygons
int64_t s_next_id = 1;

inline float clamp01(float v) { return v < 0.f ? 0.f : (v > 1.f ? 1.f : v); }

// Face3::get_closest_point_to
Vector3 closest_on_face(const Vector3 &v0, const Vector3 &v1, const Vector3 &v2, const Vector3 &p) {
    const Vector3 edge0 = v1 - v0, edge1 = v2 - v0, w = v0 - p;
    const float a = edge0.dot(edge0), b = edge0.dot(edge1), c = edge1.dot(edge1), d = edge0.dot(w), e = edge1.dot(w);
    const float det = a * c - b * b;
    float s = b * e - c * d, t = b * d - a * e;
    if (s + t < det) {
        if (s < 0.f) {
            if (t < 0.f) {
                if (d < 0.f) {
                    s = clamp01(-d / a);
                    t = 0.f;
                } else {
                    s = 0.f;
                    t = clamp01(-e / c);
                }
            } else {
                s = 0.f;
                t = clamp01(-e / c);
            }
        } else if (t < 0.f) {
            s = clamp01(-d / a);
            t = 0.f;
        } else {
            const float inv = 1.f / det;
            s *= inv;
            t *= inv;
        }
    } else if (s < 0.f) {
        const float t0 = b + d, t1 = c + e;
        if (t1 > t0) {
            s = clamp01((t1 - t0) / (a - 2 * b + c));
            t = 1 - s;
        } else {
            t = clamp01(-e / c);
            s = 0.f;
        }
    } else if (t < 0.f) {
        if (a + d > b + e) {
            s = clamp01((c + e - b - d) / (a - 2 * b + c));
            t = 1 - s;
        } else {
            s = clamp01(-d / a);
            t = 0.f;
        }
    } else {
        s = clamp01((c + e - b - d) / (a - 2 * b + c));
        t = 1.f - s;
    }
    return v0 + s * edge0 + t * edge1;
}

// Geometry3D::get_closest_point_to_segment
inline Vector3 closest_on_segment(const Vector3 &p, const Vector3 &a, const Vector3 &b) {
    const Vector3 q = p - a, n = b - a;
    const float l2 = n.length_squared();
    if (l2 < 1e-20f)
        return a;
    const float d = n.dot(q) / l2;
    if (d <= 0.f)
        return a;
    if (d >= 1.f)
        return b;
    return a + n * d;
}

inline uint64_t point_key(const Vector3 &p, float cs, float ch) {
    const int64_t x = int64_t(std::floor(p.x / cs)), y = int64_t(std::floor(p.y / ch)), z = int64_t(std::floor(p.z / cs));
    return (uint64_t(x) & 0x1FFFFF) | ((uint64_t(y) & 0x3FFFFF) << 21) | ((uint64_t(z) & 0x1FFFFF) << 43);
}

inline NavEdgeKey edge_key(const Vector3 &a, const Vector3 &b, float cs, float ch) {
    NavEdgeKey k{ point_key(a, cs, ch), point_key(b, cs, ch) };
    if (k.a > k.b)
        std::swap(k.a, k.b);
    return k;
}

inline float cross_up(const Vector3 &a, const Vector3 &b, const Vector3 &c) { // THREE_POINTS_CROSS_PRODUCT(a, b, c) · (0, 1, 0)
    return (c - a).cross(b - a).y;
}

inline float box_dist2(const MWNavMeshData::BNode &n, const Vector3 &p) {
    float d = 0;
    for (int i = 0; i < 3; ++i) {
        const float v = p[i];
        const float t = v < n.lo[i] ? n.lo[i] - v : (v > n.hi[i] ? v - n.hi[i] : 0.f);
        d += t * t;
    }
    return d;
}
}

// --- dane regionu ------------------------------------------------------------------------------------------------

void MWNavMeshData::_bind_methods() {
    ClassDB::bind_method(D_METHOD("build", "mesh"), &MWNavMeshData::build);
    ClassDB::bind_method(D_METHOD("polygon_count"), &MWNavMeshData::polygon_count);
}

void MWNavMeshData::build(const Ref<NavigationMesh> &mesh) {
    verts.clear();
    first.assign(1, 0);
    conns.clear();
    conn_first.clear();
    free_edges.clear();
    nodes.clear();
    order.clear();
    bounds = AABB();
    if (mesh.is_null())
        return;
    // siatka łączenia krawędzi: rozmiar komórki × merge_rasterizer_cell_scale (mapa Godota ogranicza skalę do 0,1)
    cell_size = float(mesh->get_cell_size()) * 0.1f;
    cell_height = float(mesh->get_cell_height()) * 0.1f;
    const PackedVector3Array src = mesh->get_vertices();
    const Vector3 *sv = src.ptr();
    const int64_t nv = src.size();
    const int count = mesh->get_polygon_count();
    first.reserve(count + 1);
    for (int i = 0; i < count; ++i) {
        const PackedInt32Array poly = mesh->get_polygon(i);
        const int32_t *pi = poly.ptr();
        const int64_t n = poly.size();
        bool ok = n >= 3;
        for (int64_t k = 0; ok && k < n; ++k)
            ok = pi[k] >= 0 && pi[k] < nv;
        for (int64_t k = 0; ok && k < n; ++k) {
            const Vector3 v = sv[pi[k]];
            if (verts.empty())
                bounds.position = v;
            else
                bounds.expand_to(v);
            verts.push_back(v);
        }
        first.push_back(uint32_t(verts.size())); // wielokąt błędny – pusty, numeracja zostaje
    }
    // łączenia wewnętrzne: dwie pierwsze krawędzie o tym samym kluczu (_build_step_find_edge_connection_pairs)
    struct Pair {
        int n = 0;
        uint32_t poly[2];
        uint32_t v[2];
    };
    std::unordered_map<NavEdgeKey, uint32_t, NavEdgeHash> index;
    std::vector<std::pair<NavEdgeKey, Pair>> pairs;
    index.reserve(verts.size());
    pairs.reserve(verts.size());
    auto next_of = [&](uint32_t poly, uint32_t v) { return v + 1 < first[poly + 1] ? v + 1 : first[poly]; };
    for (int i = 0; i < count; ++i)
        for (uint32_t v = first[i]; v < first[i + 1]; ++v) {
            const NavEdgeKey k = edge_key(verts[v], verts[next_of(i, v)], cell_size, cell_height);
            auto [it, fresh] = index.try_emplace(k, uint32_t(pairs.size()));
            if (fresh)
                pairs.push_back({ k, Pair() });
            Pair &p = pairs[it->second].second;
            if (p.n < 2) {
                p.poly[p.n] = i;
                p.v[p.n++] = v;
            }
        }
    std::vector<uint32_t> cnt(count + 1, 0);
    for (const auto &[k, p] : pairs)
        if (p.n == 2) {
            cnt[p.poly[0]]++;
            cnt[p.poly[1]]++;
        }
    conn_first.assign(count + 1, 0);
    for (int i = 0; i < count; ++i)
        conn_first[i + 1] = conn_first[i] + cnt[i];
    conns.resize(conn_first[count]);
    std::vector<uint32_t> at(conn_first.begin(), conn_first.end());
    for (const auto &[k, p] : pairs) {
        if (p.n == 2) {
            for (int s = 0; s < 2; ++s) {
                NavConn c;
                c.poly = p.poly[1 - s];
                c.start = verts[p.v[1 - s]];
                c.end = verts[next_of(p.poly[1 - s], p.v[1 - s])];
                conns[at[p.poly[s]]++] = c;
            }
        } else
            free_edges.push_back({ k, p.poly[0], verts[p.v[0]], verts[next_of(p.poly[0], p.v[0])] });
    }
    // BVH (podział w medianie środków)
    struct Item {
        Vector3 lo, hi, mid;
    };
    std::vector<Item> items(count);
    for (int i = 0; i < count; ++i) {
        if (first[i] == first[i + 1])
            continue;
        Item &t = items[i];
        t.lo = t.hi = verts[first[i]];
        for (uint32_t v = first[i]; v < first[i + 1]; ++v) {
            t.lo = t.lo.min(verts[v]);
            t.hi = t.hi.max(verts[v]);
        }
        t.mid = (t.lo + t.hi) * 0.5f;
        order.push_back(i);
    }
    if (order.empty())
        return;
    struct Job {
        uint32_t node, from, to;
    };
    std::vector<Job> jobs;
    nodes.emplace_back();
    jobs.push_back({ 0, 0, uint32_t(order.size()) });
    while (!jobs.empty()) {
        const Job j = jobs.back();
        jobs.pop_back();
        Vector3 lo = items[order[j.from]].lo, hi = items[order[j.from]].hi;
        Vector3 ml = items[order[j.from]].mid, mh = ml;
        for (uint32_t i = j.from; i < j.to; ++i) {
            const Item &t = items[order[i]];
            lo = lo.min(t.lo);
            hi = hi.max(t.hi);
            ml = ml.min(t.mid);
            mh = mh.max(t.mid);
        }
        BNode &n = nodes[j.node];
        for (int i = 0; i < 3; ++i) {
            n.lo[i] = lo[i];
            n.hi[i] = hi[i];
        }
        if (j.to - j.from <= 4) {
            n.left = j.from;
            n.count = j.to - j.from;
            continue;
        }
        const Vector3 ext = mh - ml;
        const int ax = ext.x >= ext.y && ext.x >= ext.z ? 0 : (ext.z >= ext.y ? 2 : 1);
        const uint32_t mid = (j.from + j.to) / 2;
        std::nth_element(order.begin() + j.from, order.begin() + mid, order.begin() + j.to,
            [&](uint32_t x, uint32_t y) { return items[x].mid[ax] != items[y].mid[ax] ? items[x].mid[ax] < items[y].mid[ax] : x < y; });
        const uint32_t left = uint32_t(nodes.size());
        n.left = left;
        n.count = 0;
        nodes.emplace_back();
        nodes.emplace_back();
        jobs.push_back({ left, j.from, mid });
        jobs.push_back({ left + 1, mid, j.to });
    }
}

bool MWNavMeshData::nearest(const Vector3 &p, float &best, uint32_t &poly, Vector3 &point) const {
    if (nodes.empty())
        return false;
    bool found = false;
    uint32_t stack[64];
    float dist[64];
    int sp = 0;
    stack[0] = 0;
    dist[0] = box_dist2(nodes[0], p);
    sp = 1;
    // margines: odległość do prostopadłościanu liczona w float nie może odrzucić wielokąta o równej odległości
    auto cut = [&] { return best * 1.000001f + 1e-9f; };
    while (sp > 0) {
        --sp;
        if (dist[sp] > cut())
            continue;
        const BNode &n = nodes[stack[sp]];
        if (n.count > 0) {
            for (uint32_t i = n.left; i < n.left + n.count; ++i) {
                const uint32_t q = order[i];
                for (uint32_t v = first[q] + 2; v < first[q + 1]; ++v) {
                    const Vector3 c = closest_on_face(verts[first[q]], verts[v - 1], verts[v], p);
                    const float d = c.distance_squared_to(p);
                    if (d < best || (found && d == best && q < poly)) {
                        best = d;
                        poly = q;
                        point = c;
                        found = true;
                    }
                }
            }
            continue;
        }
        const float dl = box_dist2(nodes[n.left], p), dr = box_dist2(nodes[n.left + 1], p);
        const bool lf = dl <= dr;
        stack[sp] = lf ? n.left + 1 : n.left; // dalszy pierwszy na stos
        dist[sp++] = lf ? dr : dl;
        stack[sp] = lf ? n.left : n.left + 1;
        dist[sp++] = lf ? dl : dr;
    }
    return found;
}

// --- mapa --------------------------------------------------------------------------------------------------------

void MWNavMap::_bind_methods() {
    ClassDB::bind_method(D_METHOD("add_region", "data", "layers", "edge_connections"), &MWNavMap::add_region);
    ClassDB::bind_method(D_METHOD("add_link", "start", "end", "bidirectional", "layers"), &MWNavMap::add_link);
    ClassDB::bind_method(D_METHOD("remove", "id"), &MWNavMap::remove);
    ClassDB::bind_method(D_METHOD("clear"), &MWNavMap::clear);
    ClassDB::bind_method(D_METHOD("set_edge_margin", "margin"), &MWNavMap::set_edge_margin);
    ClassDB::bind_method(D_METHOD("set_link_radius", "radius"), &MWNavMap::set_link_radius);
    ClassDB::bind_method(D_METHOD("set_costs", "costs"), &MWNavMap::set_costs);
    ClassDB::bind_method(D_METHOD("find_path", "from", "to", "layers", "costs"), &MWNavMap::find_path, DEFVAL(PackedFloat32Array()));
    ClassDB::bind_method(D_METHOD("get_last_reached"), &MWNavMap::get_last_reached);
    ClassDB::bind_method(D_METHOD("get_last_begin"), &MWNavMap::get_last_begin);
    ClassDB::bind_method(D_METHOD("get_last_end"), &MWNavMap::get_last_end);
    ClassDB::bind_method(D_METHOD("closest_point", "point"), &MWNavMap::closest_point);
    ClassDB::bind_method(D_METHOD("closest_owner", "point"), &MWNavMap::closest_owner);
    ClassDB::bind_method(D_METHOD("region_closest_point", "id", "point"), &MWNavMap::region_closest_point);
    ClassDB::bind_method(D_METHOD("has", "id"), &MWNavMap::has);
    ClassDB::bind_method(D_METHOD("info", "id"), &MWNavMap::info);
    ClassDB::bind_method(D_METHOD("stats"), &MWNavMap::stats);
}

uint32_t MWNavMap::new_slot(int64_t id) {
    uint32_t s;
    if (!free_slots.empty()) {
        s = free_slots.back();
        free_slots.pop_back();
    } else {
        s = uint32_t(owners.size());
        owners.emplace_back();
    }
    owners[s] = Owner();
    owners[s].id = id;
    slot_of[id] = s;
    seq.push_back(s);
    dirty = true;
    return s;
}

int64_t MWNavMap::add_region(const Ref<MWNavMeshData> &data, int layers, bool edge_connections) {
    ERR_FAIL_COND_V(data.is_null(), 0);
    const int64_t id = s_next_id++;
    const uint32_t s = new_slot(id);
    Owner &o = owners[s];
    o.data = data;
    o.layers = uint32_t(layers);
    o.edges = edge_connections;
    for (uint32_t i = 0; i < data->free_edges.size(); ++i)
        keys[data->free_edges[i].key].push_back({ s, i });
    return id;
}

int64_t MWNavMap::add_link(const Vector3 &a, const Vector3 &b, bool bidirectional, int layers) {
    const int64_t id = s_next_id++;
    Owner &o = owners[new_slot(id)];
    o.link = true;
    o.a = a;
    o.b = b;
    o.bidirectional = bidirectional;
    o.layers = uint32_t(layers);
    return id;
}

void MWNavMap::remove(int64_t id) {
    auto it = slot_of.find(id);
    if (it == slot_of.end())
        return;
    const uint32_t s = it->second;
    if (!owners[s].link)
        for (const MWNavMeshData::Edge &e : owners[s].data->free_edges) {
            auto k = keys.find(e.key);
            if (k == keys.end())
                continue;
            auto &v = k->second;
            v.erase(std::remove_if(v.begin(), v.end(), [s](const FreeRef &r) { return r.owner == s; }), v.end());
            if (v.empty())
                keys.erase(k);
        }
    owners[s] = Owner();
    slot_of.erase(it);
    seq.erase(std::find(seq.begin(), seq.end(), s));
    free_slots.push_back(s);
    dirty = true;
}

void MWNavMap::clear() {
    owners.clear();
    free_slots.clear();
    seq.clear();
    slot_of.clear();
    keys.clear();
    dirty = true;
}

void MWNavMap::set_edge_margin(double v) {
    edge_margin = float(v);
    dirty = true;
}
void MWNavMap::set_link_radius(double v) {
    link_radius = float(v);
    dirty = true;
}
void MWNavMap::set_costs(const PackedFloat32Array &c) {
    def_costs.assign(c.ptr(), c.ptr() + c.size());
}

// Łączenia między właścicielami po zmianie zestawu (przy pierwszym pytaniu): wspólne krawędzie, krawędzie w odległości
// edge_margin (tylko regiony z łączeniem krawędzi), końce połączeń.
void MWNavMap::refresh() {
    if (!dirty)
        return;
    dirty = false;
    ++n_rebuilds;
    total_polys = 0;
    for (uint32_t s : seq) {
        owners[s].ext.clear();
        owners[s].connected = false;
        if (!owners[s].link) {
            owners[s].base = total_polys;
            total_polys += owners[s].polys();
        }
    }
    for (uint32_t s : seq) // jak w Godocie: wielokąty połączeń po wielokątach regionów
        if (owners[s].link) {
            owners[s].base = total_polys;
            total_polys += 1;
        }
    if (state.size() < total_polys)
        state.resize(total_polys);
    auto edge_of = [&](const FreeRef &r) -> const MWNavMeshData::Edge & { return owners[r.owner].data->free_edges[r.edge]; };
    // wspólne krawędzie dwóch regionów; wolne krawędzie regionów z łączeniem trafiają do siatki sąsiedztwa
    struct Loose {
        uint32_t owner, edge;
    };
    std::vector<Loose> loose;
    for (uint32_t s : seq) {
        Owner &o = owners[s];
        if (o.link)
            continue;
        const auto &fe = o.data->free_edges;
        for (uint32_t i = 0; i < fe.size(); ++i) {
            const auto &v = keys.find(fe[i].key)->second;
            if (v.size() >= 2) {
                if (v[0].owner == s && v[0].edge == i) { // para liczona raz
                    const MWNavMeshData::Edge &e1 = edge_of(v[0]), &e2 = edge_of(v[1]);
                    owners[v[0].owner].ext[e1.poly].push_back({ v[1].owner, e2.poly, e2.start, e2.end });
                    owners[v[1].owner].ext[e2.poly].push_back({ v[0].owner, e1.poly, e1.start, e1.end });
                }
            } else if (o.edges)
                loose.push_back({ s, i });
        }
    }
    if (loose.size() > 1 && edge_margin > 0.f) {
        // kandydaci z siatki XZ o oczku 2 m; warunki jak _build_step_edge_connection_margin_connections
        const float cell = 2.f, m2 = edge_margin * edge_margin;
        std::unordered_map<uint64_t, std::vector<uint32_t>> grid;
        auto gk = [](int64_t x, int64_t z) { return (uint64_t(uint32_t(x)) << 32) | uint32_t(z); };
        auto span = [&](const MWNavMeshData::Edge &e, float grow, int64_t &x0, int64_t &x1, int64_t &z0, int64_t &z1) {
            x0 = int64_t(std::floor((std::min(e.start.x, e.end.x) - grow) / cell));
            x1 = int64_t(std::floor((std::max(e.start.x, e.end.x) + grow) / cell));
            z0 = int64_t(std::floor((std::min(e.start.z, e.end.z) - grow) / cell));
            z1 = int64_t(std::floor((std::max(e.start.z, e.end.z) + grow) / cell));
        };
        int64_t x0, x1, z0, z1;
        for (uint32_t i = 0; i < loose.size(); ++i) {
            span(owners[loose[i].owner].data->free_edges[loose[i].edge], 0.f, x0, x1, z0, z1);
            for (int64_t x = x0; x <= x1; ++x)
                for (int64_t z = z0; z <= z1; ++z)
                    grid[gk(x, z)].push_back(i);
        }
        std::vector<uint32_t> cand;
        for (uint32_t i = 0; i < loose.size(); ++i) {
            const MWNavMeshData::Edge &fe = owners[loose[i].owner].data->free_edges[loose[i].edge];
            cand.clear();
            span(fe, edge_margin, x0, x1, z0, z1);
            for (int64_t x = x0; x <= x1; ++x)
                for (int64_t z = z0; z <= z1; ++z) {
                    auto g = grid.find(gk(x, z));
                    if (g != grid.end())
                        cand.insert(cand.end(), g->second.begin(), g->second.end());
                }
            std::sort(cand.begin(), cand.end());
            cand.erase(std::unique(cand.begin(), cand.end()), cand.end());
            const Vector3 ev = fe.end - fe.start;
            const float l2 = ev.length_squared();
            for (uint32_t j : cand) {
                if (loose[j].owner == loose[i].owner)
                    continue;
                const MWNavMeshData::Edge &oe = owners[loose[j].owner].data->free_edges[loose[j].edge];
                const float r1 = ev.dot(oe.start - fe.start) / l2, r2 = ev.dot(oe.end - fe.start) / l2;
                if ((r1 < 0.f && r2 < 0.f) || (r1 > 1.f && r2 > 1.f))
                    continue;
                const Vector3 self1 = ev * clamp01(r1) + fe.start;
                const Vector3 other1 = r1 >= 0.f && r1 <= 1.f ? oe.start : oe.start.lerp(oe.end, (1.f - r1) / (r2 - r1));
                if (!(other1.distance_squared_to(self1) <= m2))
                    continue;
                const Vector3 self2 = ev * clamp01(r2) + fe.start;
                const Vector3 other2 = r2 >= 0.f && r2 <= 1.f ? oe.end : oe.start.lerp(oe.end, (0.f - r1) / (r2 - r1));
                if (!(other2.distance_squared_to(self2) <= m2))
                    continue;
                owners[loose[i].owner].ext[fe.poly].push_back({ loose[j].owner, oe.poly, (self1 + other1) / 2.f, (self2 + other2) / 2.f });
            }
        }
    }
    // połączenia (_build_step_navlink_connections): najbliższy wielokąt w promieniu link_radius obu końców
    const float lr2 = link_radius * link_radius;
    for (uint32_t s : seq) {
        if (!owners[s].link)
            continue;
        const Vector3 a = owners[s].a, b = owners[s].b;
        float da = lr2, db = lr2;
        uint32_t oa = 0, pa = 0, ob = 0, pb = 0;
        Vector3 ca, cb;
        bool ha = false, hb = false;
        for (uint32_t r : seq) {
            const Owner &o = owners[r];
            if (o.link || o.data->nodes.empty())
                continue;
            const AABB box = o.data->bounds.grow(link_radius);
            const bool ia = box.has_point(a), ib = box.has_point(b);
            uint32_t p = 0;
            Vector3 c;
            if (ia && o.data->nearest(a, da, p, c)) {
                ha = true;
                oa = r;
                pa = p;
                ca = c;
            }
            if (ib && o.data->nearest(b, db, p, c)) {
                hb = true;
                ob = r;
                pb = p;
                cb = c;
            }
        }
        if (!ha || !hb)
            continue;
        owners[s].connected = true;
        owners[s].ca = ca;
        owners[s].cb = cb;
        owners[oa].ext[pa].push_back({ s, 0, ca, ca });
        owners[s].ext[0].push_back({ ob, pb, cb, cb });
        if (owners[s].bidirectional) {
            owners[ob].ext[pb].push_back({ s, 0, cb, cb });
            owners[s].ext[0].push_back({ oa, pa, ca, ca });
        }
    }
}

bool MWNavMap::nearest_poly(const Vector3 &p, uint32_t layers, float &best, uint32_t &owner, uint32_t &poly, Vector3 &pt) const {
    bool found = false;
    for (uint32_t s : seq) {
        const Owner &o = owners[s];
        if (o.link || (o.layers & layers) == 0)
            continue;
        if (o.data->nearest(p, best, poly, pt)) {
            owner = s;
            found = true;
        }
    }
    return found;
}

// --- kopiec (NavPolyTravelCostGreaterThan: mniejszy koszt całkowity, przy równym – bliżej celu) -------------------------------

bool MWNavMap::heap_less(uint32_t a, uint32_t b) const { // a droższy niż b
    const PolyState &x = state[a], &y = state[b];
    const float fa = x.total(), fb = y.total();
    return fa != fb ? fa > fb : x.to_goal > y.to_goal;
}

bool MWNavMap::heap_up_moved(uint32_t i) {
    const uint32_t v = heap[i], from = i;
    while (i > 0) {
        const uint32_t p = (i - 1) / 2;
        if (!heap_less(heap[p], v))
            break;
        heap[i] = heap[p];
        state[heap[i]].heap = i;
        i = p;
    }
    heap[i] = v;
    state[v].heap = i;
    return i != from;
}

void MWNavMap::heap_down(uint32_t i) {
    const uint32_t v = heap[i];
    uint32_t c = 2 * i + 1;
    while (c < heap.size()) {
        if (c + 1 < heap.size() && heap_less(heap[c], heap[c + 1]))
            ++c;
        if (heap_less(heap[c], v))
            break;
        heap[i] = heap[c];
        state[heap[i]].heap = i;
        i = c;
        c = 2 * i + 1;
    }
    heap[i] = v;
    state[v].heap = i;
}

uint32_t MWNavMap::heap_pop() {
    const uint32_t v = heap[0];
    state[v].heap = UINT32_MAX;
    heap[0] = heap.back();
    heap.pop_back();
    if (!heap.empty()) {
        state[heap[0]].heap = 0;
        heap_down(0);
    }
    return v;
}

// --- A* ----------------------------------------------------------------------------------------------------------

void MWNavMap::visit(uint32_t gid, const NavConn &c, float cost, uint32_t layers, const Vector3 &goal, const std::vector<float> &cost_of) {
    const Owner &o = owners[c.owner];
    if ((o.layers & layers) == 0)
        return;
    const PolyState &from = state[gid];
    const Vector3 entry = closest_on_segment(from.entry, c.start, c.end);
    const float traveled = from.entry.distance_to(entry) * cost + from.traveled;
    const uint32_t ng = o.base + c.poly;
    PolyState &n = state[ng];
    if (n.stamp != stamp) {
        n.stamp = stamp;
        n.heap = UINT32_MAX;
        n.traveled = FLT_MAX;
        n.owner = c.owner;
        n.poly = c.poly;
    }
    if (!(traveled < n.traveled))
        return;
    n.back = gid;
    n.back_start = c.start;
    n.back_end = c.end;
    n.traveled = traveled;
    n.to_goal = entry.distance_to(goal) * cost_of[c.owner];
    n.entry = entry;
    if (n.heap != UINT32_MAX) {
        if (!heap_up_moved(n.heap))
            heap_down(n.heap);
    } else {
        heap.push_back(ng);
        n.heap = uint32_t(heap.size()) - 1;
        heap_up_moved(n.heap);
    }
}

// Jeden przebieg: true – dotarł do goal_gid. reach – odwiedzony wielokąt z wejściem najbliżej target (cel nieosiągalny).
bool MWNavMap::search(uint32_t begin, const Vector3 &begin_pt, uint32_t goal_gid, const Vector3 &goal, const Vector3 &target,
    uint32_t layers, const std::vector<float> &cost_of, int limit, uint32_t &last, int64_t &reach) {
    ++stamp;
    if (stamp == 0) { // przepełnienie licznika
        for (PolyState &s : state)
            s.stamp = 0;
        stamp = 1;
    }
    heap.clear();
    PolyState &b = state[begin];
    b.stamp = stamp;
    b.heap = UINT32_MAX;
    b.back = -1;
    b.entry = b.back_start = b.back_end = begin_pt;
    b.traveled = 0.f;
    b.to_goal = 0.f;
    float reach_d = FLT_MAX;
    reach = -1;
    uint32_t cur = begin;
    int pops = 0;
    while (true) {
        ++pops;
        const uint32_t os = state[cur].owner, op = state[cur].poly;
        const float cost = cost_of[os];
        const Owner &o = owners[os];
        if (!o.link) {
            const MWNavMeshData &d = *o.data.ptr();
            for (uint32_t i = d.conn_first[op]; i < d.conn_first[op + 1]; ++i) {
                NavConn c = d.conns[i];
                c.owner = os;
                visit(cur, c, cost, layers, goal, cost_of);
            }
        }
        auto e = o.ext.find(op);
        if (e != o.ext.end())
            for (const NavConn &c : e->second)
                visit(cur, c, cost, layers, goal, cost_of);
        if (limit > 0 && pops >= limit) {
            ++n_limit;
            break;
        }
        if (heap.empty())
            break;
        cur = heap_pop();
        const float d = state[cur].entry.distance_squared_to(target);
        if (d < reach_d) {
            reach_d = d;
            reach = cur;
        }
        if (cur == goal_gid) {
            n_pops += pops;
            last = cur;
            return true;
        }
    }
    n_pops += pops;
    return false;
}

void MWNavMap::poly_verts(uint32_t owner, uint32_t poly, const Vector3 *&v, uint32_t &n) const {
    static thread_local Vector3 lv[4];
    const Owner &o = owners[owner];
    if (o.link) { // cienki wielokąt od początku do końca połączenia
        lv[0] = lv[1] = o.ca;
        lv[2] = lv[3] = o.cb;
        v = lv;
        n = 4;
        return;
    }
    v = o.data->verts.data() + o.data->first[poly];
    n = o.data->first[poly + 1] - o.data->first[poly];
}

PackedVector3Array MWNavMap::find_path(const Vector3 &from, const Vector3 &to, int layers, const PackedFloat32Array &costs) {
    PackedVector3Array out;
    refresh();
    ++n_queries;
    last_reached = false;
    const uint32_t lay = uint32_t(layers);
    float d1 = FLT_MAX, d2 = FLT_MAX;
    uint32_t bo = 0, bp = 0, eo = 0, ep = 0;
    Vector3 begin_pt, end_pt;
    if (!nearest_poly(from, lay, d1, bo, bp, begin_pt) || !nearest_poly(to, lay, d2, eo, ep, end_pt))
        return out;
    last_begin = begin_pt;
    last_end = end_pt;
    last_reached = true;
    if (bo == eo && bp == ep) {
        out.push_back(begin_pt);
        out.push_back(end_pt);
        return out;
    }
    // koszt przejścia właściciela wg warstwy (region/połączenie ma jedną)
    std::vector<float> cost_of(owners.size(), 1.f);
    const float *cp = costs.size() > 0 ? costs.ptr() : def_costs.data();
    const size_t cn = costs.size() > 0 ? size_t(costs.size()) : def_costs.size();
    for (uint32_t s : seq) {
        uint32_t l = owners[s].layers;
        uint32_t bit = 0;
        while (l > 1) {
            l >>= 1;
            ++bit;
        }
        cost_of[s] = bit < cn ? cp[bit] : 1.f;
    }
    const uint32_t begin = owners[bo].base + bp;
    uint32_t goal_gid = owners[eo].base + ep;
    state[begin].owner = bo;
    state[begin].poly = bp;
    uint32_t last = 0;
    int64_t reach = -1;
    if (!search(begin, begin_pt, goal_gid, end_pt, to, lay, cost_of, MAX_POLYGONS, last, reach)) {
        // cel nieosiągalny: droga do odwiedzonego wielokąta najbliżej celu
        ++n_second;
        last_reached = false;
        const Vector3 *v;
        uint32_t n;
        float ed = FLT_MAX;
        if (reach >= 0) {
            poly_verts(state[reach].owner, state[reach].poly, v, n);
            for (uint32_t i = 2; i < n; ++i) {
                const Vector3 c = closest_on_face(v[0], v[i - 1], v[i], to);
                const float d = c.distance_squared_to(to);
                if (d < ed) {
                    ed = d;
                    end_pt = c;
                }
            }
        }
        bool on_start = false;
        poly_verts(bo, bp, v, n);
        for (uint32_t i = 2; i < n; ++i) {
            const Vector3 c = closest_on_face(v[0], v[i - 1], v[i], to);
            const float d = c.distance_squared_to(to);
            if (d < ed) {
                ed = d;
                end_pt = c;
                on_start = true;
            }
        }
        if (on_start || reach < 0) {
            out.push_back(begin_pt);
            out.push_back(end_pt);
            return out;
        }
        goal_gid = uint32_t(reach);
        int64_t r2 = -1;
        // bez limitu: przebieg nie wychodzi poza to, co odwiedził pierwszy, a wielokąt końcowy jest osiągalny
        if (!search(begin, begin_pt, goal_gid, end_pt, to, lay, cost_of, 0, last, r2)) {
            ERR_PRINT("MWNavMap: reachable polygon not found in the second pass");
            out.push_back(begin_pt);
            out.push_back(end_pt);
            return out;
        }
    }
    // lejek od końca (_query_task_post_process_corridorfunnel)
    std::vector<Vector3> pts;
    auto clip = [&](uint32_t f, const Vector3 &to_point, uint32_t to_poly) {
        const Vector3 a = pts.back();
        if (a.is_equal_approx(to_point))
            return;
        Vector3 nrm = (a - to_point).cross(Vector3(0, 1, 0));
        if (nrm == Vector3())
            return;
        nrm.normalize();
        const float pd = nrm.dot(a);
        while (f != to_poly) {
            const Vector3 s = state[f].back_start, e = state[f].back_end;
            if (state[f].back < 0)
                return;
            f = uint32_t(state[f].back);
            if (s.is_equal_approx(e))
                continue;
            // Plane::intersects_segment
            const Vector3 seg = s - e;
            const float den = nrm.dot(seg);
            if (Math::is_zero_approx(den))
                continue;
            const float dist = (nrm.dot(s) - pd) / den;
            if (dist < -float(CMP_EPSILON) || dist > 1.f + float(CMP_EPSILON))
                continue;
            const Vector3 x = s - seg * dist;
            if (!x.is_equal_approx(to_point) && !x.is_equal_approx(pts.back()))
                pts.push_back(x);
        }
    };
    uint32_t apex = last;
    if (end_pt.is_equal_approx(closest_on_segment(end_pt, state[apex].back_start, state[apex].back_end)) && state[apex].back >= 0)
        apex = uint32_t(state[apex].back);
    Vector3 apex_pt = end_pt, left_portal = end_pt, right_portal = end_pt;
    uint32_t left_poly = apex, right_poly = apex;
    int64_t p = apex;
    pts.push_back(end_pt);
    while (p >= 0) {
        Vector3 left = state[p].back_start, right = state[p].back_end;
        if (cross_up(apex_pt, left, right) < 0)
            std::swap(left, right);
        bool skip = false;
        if (cross_up(apex_pt, left_portal, left) >= 0) {
            if (left_portal == apex_pt || cross_up(apex_pt, left, right_portal) > 0) {
                left_poly = uint32_t(p);
                left_portal = left;
            } else {
                clip(apex, right_portal, right_poly);
                apex_pt = right_portal;
                p = right_poly;
                left_poly = apex = right_poly;
                left_portal = right_portal = apex_pt;
                pts.push_back(apex_pt);
                skip = true;
            }
        }
        if (!skip && cross_up(apex_pt, right_portal, right) <= 0) {
            if (right_portal == apex_pt || cross_up(apex_pt, right, left_portal) < 0) {
                right_poly = uint32_t(p);
                right_portal = right;
            } else {
                clip(apex, left_portal, left_poly);
                apex_pt = left_portal;
                p = left_poly;
                right_poly = apex = left_poly;
                left_portal = right_portal = apex_pt;
                pts.push_back(apex_pt);
            }
        }
        p = state[p].back;
    }
    if (pts.back() != begin_pt)
        pts.push_back(begin_pt);
    out.resize(int64_t(pts.size()));
    Vector3 *w = out.ptrw();
    for (size_t i = 0; i < pts.size(); ++i)
        w[i] = pts[pts.size() - 1 - i];
    return out;
}

// --- pytania pomocnicze ------------------------------------------------------------------------------------------

Vector3 MWNavMap::closest_point(const Vector3 &p) const {
    float best = FLT_MAX;
    uint32_t o = 0, q = 0;
    Vector3 pt;
    nearest_poly(p, UINT32_MAX, best, o, q, pt);
    return pt;
}

int64_t MWNavMap::closest_owner(const Vector3 &p) const {
    float best = FLT_MAX;
    uint32_t o = 0, q = 0;
    Vector3 pt;
    return nearest_poly(p, UINT32_MAX, best, o, q, pt) ? owners[o].id : 0;
}

Vector3 MWNavMap::region_closest_point(int64_t id, const Vector3 &p) const {
    auto it = slot_of.find(id);
    Vector3 pt;
    if (it == slot_of.end() || owners[it->second].link)
        return pt;
    float best = FLT_MAX;
    uint32_t q = 0;
    owners[it->second].data->nearest(p, best, q, pt);
    return pt;
}

Dictionary MWNavMap::info(int64_t id) const {
    Dictionary d;
    auto it = slot_of.find(id);
    if (it == slot_of.end())
        return d;
    const Owner &o = owners[it->second];
    d["link"] = o.link;
    d["layers"] = int64_t(o.layers);
    if (o.link) {
        d["start"] = o.a;
        d["end"] = o.b;
        d["bidirectional"] = o.bidirectional;
        d["connected"] = o.connected;
    } else {
        d["edge_connections"] = o.edges;
        d["polygons"] = o.data->polygon_count();
    }
    return d;
}

Dictionary MWNavMap::stats() const {
    Dictionary d;
    int64_t regions = 0, links = 0;
    for (uint32_t s : seq)
        (owners[s].link ? links : regions)++;
    d["regions"] = regions;
    d["links"] = links;
    d["polygons"] = int64_t(total_polys);
    d["queries"] = int64_t(n_queries);
    d["polygons_visited"] = int64_t(n_pops);
    d["unreachable"] = int64_t(n_second);
    d["limit_hits"] = int64_t(n_limit);
    d["rebuilds"] = int64_t(n_rebuilds);
    return d;
}
}
