#include "glassworks_ui_backend.h"

#include "logos_sdk.h"

QString GlassworksUiBackend::play()
{
    return modules().glassworks_core.launch();
}

QString GlassworksUiBackend::refresh()
{
    return modules().glassworks_core.status();
}

QString GlassworksUiBackend::dial(QString address)
{
    return modules().glassworks_core.dial(address);
}
