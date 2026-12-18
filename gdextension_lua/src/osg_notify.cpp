// Shim: osg::notify dla Matrix* (mw_lua – bez całej biblioteki osg).
#include <osg/Notify>
#include <iostream>
namespace osg {
bool isNotifyEnabled(NotifySeverity) { return false; }
std::ostream& notify(const NotifySeverity) { static std::ostream n(nullptr); return n; }
}
