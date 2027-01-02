#include "glassworks_ui_backend.h"

#include "logos_sdk.h"

#include <QDir>
#include <QSettings>
#include <QUrl>

#include <memory>

static std::unique_ptr<QSettings> nodeSettings()
{
    const QString dir = qEnvironmentVariable("LOGOS_USER_DIR");
    if (dir.isEmpty())
        return std::make_unique<QSettings>(QStringLiteral("Logos"), QStringLiteral("BlockchainUI"));
    return std::make_unique<QSettings>(QDir(dir).filePath(QStringLiteral("BlockchainUI/settings.ini")), QSettings::IniFormat);
}

static QString localPath(const QString& saved)
{
    return saved.startsWith(QStringLiteral("file:")) ? QUrl(saved).toLocalFile() : saved;
}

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

QString GlassworksUiBackend::live(qulonglong since)
{
    return modules().glassworks_core.live(since);
}

QString GlassworksUiBackend::wake()
{
    const auto saved = nodeSettings();
    const QString named = qEnvironmentVariable("LB_CONFIG_PATH");
    const QString config = named.isEmpty() ? saved->value(QStringLiteral("userConfigPath")).toString() : named;
    const QString deployment = saved->value(QStringLiteral("deploymentConfigPath")).toString();
    return modules().glassworks_core.wake(localPath(config), localPath(deployment));
}
