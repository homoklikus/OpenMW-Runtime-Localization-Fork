// Shim (mw_lua): ESMReader/ESMWriter z OpenMW są potrzebne components/lua tylko do zapisu/odczytu konfiguracji
// i stanu skryptów w formacie ESM. Port zapisuje stan w JSON (ScriptsContainer::save → ESM::LuaScripts →
// własna serializacja), a konfigurację LUAL eksportuje konwerter – te metody nie są wywoływane.
#include <components/esm3/esmreader.hpp>
#include <components/esm3/esmwriter.hpp>
#include <stdexcept>
namespace
{
    [[noreturn]] void unsupported() { throw std::logic_error("mw_lua: ESM reader/writer not available"); }
}
namespace ESM
{
    void ESMWriter::write(const char*, size_t) { unsupported(); }
    void ESMWriter::startSubRecord(NAME) { unsupported(); }
    void ESMWriter::endRecord(NAME) { unsupported(); }
    void ESMWriter::writeHNString(NAME, std::string_view) { unsupported(); }
    void ESMWriter::writeHRefId(RefId) { unsupported(); }
    bool ESMReader::isNextSub(NAME) { unsupported(); }
    void ESMReader::getSubHeader() { unsupported(); }
    std::string ESMReader::getHString() { unsupported(); }
    void ESMReader::fail(std::string_view) { unsupported(); }
    void ESMReader::getSubNameIs(NAME) { unsupported(); }
    RefId ESMReader::getRefId(std::size_t) { unsupported(); }
    std::string ESMReader::getHNString(NAME) { unsupported(); }
}
