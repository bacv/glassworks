#pragma once

#include "logos_module_context.h"
#include "rep_glassworks_ui_source.h"

class GlassworksUiBackend : public GlassworksUiSimpleSource, public LogosModuleContext
{
public:
    QString play() override;
    QString refresh() override;
    QString dial(QString address) override;
    QString live(qulonglong since) override;
    QString wake() override;
};
