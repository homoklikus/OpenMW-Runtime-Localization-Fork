// MWNavMap – mapa nawigacji portu (etap 12): wyszukiwanie drogi po wielokątach siatki wypieczonej przez Godota/Recast.
// Zastępuje mapy NavigationServer3D. Semantyka (łączenie krawędzi, połączenia, A*, lejek) za modules/navigation_3d Godota 4.8
// (licencja MIT, © Godot Engine contributors), z różnicami:
//  * początek i cel szukane w drzewie BVH regionów, nie przeglądem wszystkich wielokątów mapy (ok. 3 ms na pytanie w mieście);
//  * zmiana regionu działa od razu i przelicza tylko jego połączenia (Godot buduje całą mapę od nowa w tle);
//  * limit wielokątów jest liczony osobno dla obu przebiegów A*. Godot sumuje je (path_search_max_polygons = 4096), więc
//    przy nieosiągalnym celu drugi przebieg urywał się w połowie: „Invalid navigation index or connection pointers”,
//    a zwrócona droga kończyła się przy starcie;
//  * koszty obszarów (DetourNavigator::AreaCosts) są parametrem pytania, bez kopii mapy na każdy zestaw kosztów.
#pragma once
#include <godot_cpp/classes/navigation_mesh.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/aabb.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_vector3_array.hpp>

#include <cstdint>
#include <memory>
#include <unordered_map>
#include <vector>

namespace mwgodot {

struct NavConn {
    uint32_t owner = 0; // miejsce właściciela wielokąta w tablicy mapy
    uint32_t poly = 0;
    godot::Vector3 start, end; // przejście
};

struct NavEdgeKey {
    uint64_t a = 0, b = 0;
    bool operator==(const NavEdgeKey &o) const { return a == o.a && b == o.b; }
};
struct NavEdgeHash {
    size_t operator()(const NavEdgeKey &k) const { return size_t((k.a * 0x9E3779B97F4A7C15ull) ^ (k.b * 0xC2B2AE3D27D4EB4Full)); }
};

// Niezmienne dane regionu (wielokąty, łączenia wewnętrzne, wolne krawędzie, BVH) – można budować w wątku puli.
class MWNavMeshData : public godot::RefCounted {
    GDCLASS(MWNavMeshData, godot::RefCounted)
public:
    struct Edge {
        NavEdgeKey key;
        uint32_t poly;
        godot::Vector3 start, end;
    };
    struct BNode {
        float lo[3], hi[3];
        uint32_t left = 0; // węzeł wewnętrzny: dzieci left, left + 1; liść: count > 0, wielokąty order[left…]
        uint32_t count = 0;
    };
    std::vector<godot::Vector3> verts; // wierzchołki kolejnych wielokątów
    std::vector<uint32_t> first; // początek wielokąta w verts (rozmiar: liczba wielokątów + 1)
    std::vector<NavConn> conns; // owner niewypełniony (ten sam region)
    std::vector<uint32_t> conn_first;
    std::vector<Edge> free_edges;
    std::vector<BNode> nodes;
    std::vector<uint32_t> order;
    godot::AABB bounds;
    float cell_size = 0.25f, cell_height = 0.25f;

    void build(const godot::Ref<godot::NavigationMesh> &mesh);
    int polygon_count() const { return first.empty() ? 0 : int(first.size()) - 1; }
    // Najbliższy wielokąt: mniejsza odległość, przy równej – niższy numer (kolejność przeglądu w Godocie).
    // best – kwadrat dotychczasowej najmniejszej odległości (wyniki nie mniejsze są pomijane).
    bool nearest(const godot::Vector3 &p, float &best, uint32_t &poly, godot::Vector3 &point) const;

protected:
    static void _bind_methods();
};

class MWNavMap : public godot::RefCounted {
    GDCLASS(MWNavMap, godot::RefCounted)
public:
    int64_t add_region(const godot::Ref<MWNavMeshData> &data, int layers, bool edge_connections);
    int64_t add_link(const godot::Vector3 &a, const godot::Vector3 &b, bool bidirectional, int layers);
    void remove(int64_t id); // region albo połączenie
    void clear();
    void set_edge_margin(double v);
    void set_link_radius(double v);
    void set_costs(const godot::PackedFloat32Array &costs); // domyślne koszty wg bitu warstwy
    // Droga (punkty jak map_get_path z optymalizacją); costs – koszt przejścia wg bitu warstwy, pusta – domyślne.
    godot::PackedVector3Array find_path(const godot::Vector3 &from, const godot::Vector3 &to, int layers,
        const godot::PackedFloat32Array &costs);
    bool get_last_reached() const { return last_reached; }
    godot::Vector3 get_last_begin() const { return last_begin; }
    godot::Vector3 get_last_end() const { return last_end; }
    godot::Vector3 closest_point(const godot::Vector3 &p) const;
    int64_t closest_owner(const godot::Vector3 &p) const;
    godot::Vector3 region_closest_point(int64_t id, const godot::Vector3 &p) const;
    bool has(int64_t id) const { return slot_of.count(id) != 0; }
    godot::Dictionary info(int64_t id) const; // testy i diagnostyka
    godot::Dictionary stats() const;

protected:
    static void _bind_methods();

private:
    struct Owner {
        int64_t id = 0; // 0 – wolne miejsce
        bool link = false;
        bool edges = false;
        uint32_t layers = 1;
        godot::Ref<MWNavMeshData> data;
        std::unordered_map<uint32_t, std::vector<NavConn>> ext; // wielokąt → łączenia z innymi właścicielami
        // połączenie
        godot::Vector3 a, b, ca, cb; // końce zadane i na siatce
        bool bidirectional = false, connected = false;
        uint32_t base = 0; // numer pierwszego wielokąta w tablicach zapytania
        uint32_t polys() const { return link ? 1u : uint32_t(data->polygon_count()); }
    };
    struct PolyState {
        uint32_t stamp = 0;
        uint32_t heap = UINT32_MAX;
        uint32_t owner = 0, poly = 0;
        int64_t back = -1;
        godot::Vector3 back_start, back_end, entry;
        float traveled = 0, to_goal = 0;
        float total() const { return traveled + to_goal; }
    };
    struct FreeRef {
        uint32_t owner, edge;
    };

    std::vector<Owner> owners;
    std::vector<uint32_t> free_slots;
    std::vector<uint32_t> seq; // kolejność dodania (jak lista regionów mapy)
    std::unordered_map<int64_t, uint32_t> slot_of;
    std::unordered_map<NavEdgeKey, std::vector<FreeRef>, NavEdgeHash> keys;
    std::vector<PolyState> state;
    std::vector<uint32_t> heap;
    uint32_t stamp = 0;
    uint32_t total_polys = 0;
    bool dirty = true;
    float edge_margin = 0.25f, link_radius = 1.0f;
    std::vector<float> def_costs{ 1.f };
    bool last_reached = false; // ostatnie find_path: droga dochodzi do wielokąta najbliższego celowi
    godot::Vector3 last_begin, last_end; // … punkty siatki najbliższe początkowi i celowi
    uint64_t n_queries = 0, n_pops = 0, n_second = 0, n_limit = 0, n_rebuilds = 0;

    uint32_t new_slot(int64_t id);
    void refresh();
    bool nearest_poly(const godot::Vector3 &p, uint32_t layers, float &best, uint32_t &owner, uint32_t &poly, godot::Vector3 &pt) const;
    void visit(uint32_t gid, const NavConn &c, float cost, uint32_t layers, const godot::Vector3 &goal, const std::vector<float> &cost_of);
    bool search(uint32_t begin, const godot::Vector3 &begin_pt, uint32_t goal_gid, const godot::Vector3 &goal, const godot::Vector3 &target,
        uint32_t layers, const std::vector<float> &cost_of, int limit, uint32_t &last, int64_t &reach);
    bool heap_less(uint32_t a, uint32_t b) const;
    bool heap_up_moved(uint32_t i);
    void heap_down(uint32_t i);
    uint32_t heap_pop();
    void poly_verts(uint32_t owner, uint32_t poly, const godot::Vector3 *&v, uint32_t &n) const;
};
}
