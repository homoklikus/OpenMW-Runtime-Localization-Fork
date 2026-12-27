#include "mw_native.h"
#include <godot_cpp/core/class_db.hpp>
#include <cstring>

using namespace godot;
namespace mwgodot {

int MWNative::lod_child(const Array &levels, double dist) {
    for (int64_t i = levels.size() - 1; i >= 0; --i) {
        const Array l = levels[i];
        if (dist >= double(l[0]) && dist < double(l[1]))
            return int(i);
    }
    return -1;
}

void MWNative::update_lod(Node3D *n, const Array &levels, const Vector3 &center, Camera3D *cam) {
    if (n == nullptr || cam == nullptr)
        return;
    const int on = lod_child(levels, n->get_global_transform().affine_inverse().xform(cam->get_global_position()).distance_to(center));
    int i = 0;
    for (int c = 0; c < n->get_child_count(); ++c) {
        Node3D *ch = Object::cast_to<Node3D>(n->get_child(c));
        if (ch == nullptr)
            continue;
        const Variant e = ch->get_meta("extras", Variant());
        const Dictionary extras = e.get_type() == Variant::DICTIONARY ? Dictionary(e) : Dictionary();
        const int idx = extras.get("mw_lod_child", i);
        ++i;
        if (!bool(extras.get("mw_hidden", false)) && ch->is_visible() != (idx == on))
            ch->set_visible(idx == on);
    }
}

void MWNative::_bind_methods() {
    ClassDB::bind_static_method("MWNative", D_METHOD("lod_child", "levels", "dist"), &MWNative::lod_child);
    ClassDB::bind_static_method("MWNative", D_METHOD("update_lod", "node", "levels", "center", "camera"), &MWNative::update_lod);
    ClassDB::bind_method(D_METHOD("decode_vhgt", "vhgt"), &MWNative::decode_vhgt);
    ClassDB::bind_method(D_METHOD("version"), &MWNative::version);
}

PackedFloat32Array MWNative::decode_vhgt(const PackedByteArray &vhgt) const {
    PackedFloat32Array out;
    if (vhgt.size() < 4 + 65 * 65)
        return out;
    out.resize(65 * 65);
    const uint8_t *p = vhgt.ptr();
    float offset;
    std::memcpy(&offset, p, 4);
    const int8_t *d = reinterpret_cast<const int8_t *>(p + 4);
    float *o = out.ptrw();
    float row = offset;
    for (int y = 0; y < 65; ++y) {
        row += d[y * 65];
        float col = row;
        o[y * 65] = col * 8.0f;
        for (int x = 1; x < 65; ++x) {
            col += d[y * 65 + x];
            o[y * 65 + x] = col * 8.0f;
        }
    }
    return out;
}
}
