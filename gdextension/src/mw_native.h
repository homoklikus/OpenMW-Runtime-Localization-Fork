// Minimalne rozszerzenie GDExtension (test łańcucha narzędzi C++): natywne dekodowanie VHGT.
#pragma once
#include <godot_cpp/classes/camera3d.hpp>
#include <godot_cpp/classes/node3d.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>

namespace mwgodot {
class MWNative : public godot::RefCounted {
    GDCLASS(MWNative, godot::RefCounted)
protected:
    static void _bind_methods();
public:
    // VHGT (4 B offset + 65×65 int8) → 65×65 wysokości w jednostkach gry
    godot::PackedFloat32Array decode_vhgt(const godot::PackedByteArray &vhgt) const;
    // NiLODNode (OpenMW 0.52, RemoveLodOverlapVisitor): widoczne ostatnie dziecko, którego zakres [od, do) zawiera odległość (m) kamery od
    // środka LOD; −1 – żadne. Poziomy: [[od, do]]; numer dziecka i ukrycie – extras „mw_lod_child”, „mw_hidden”
    static int lod_child(const godot::Array &levels, double dist);
    static void update_lod(godot::Node3D *n, const godot::Array &levels, const godot::Vector3 &center, godot::Camera3D *cam);
    godot::String version() const { return "mw_native 0.1"; }
};
}
