#include "app.h"

#include <QFontDatabase>
#include <QGuiApplication>
#include <QIcon>
#include <QImageReader>
#include <QQmlApplicationEngine>
#include <QQuickWindow>
#include <clocale>

void app::configureEnvironment()
{
#if defined(Q_OS_LINUX)
    // Portal file dialogs: native on every desktop, without pulling in widgets.
    if (!qEnvironmentVariableIsSet("QT_QPA_PLATFORMTHEME"))
        qputenv("QT_QPA_PLATFORMTHEME", "xdgdesktopportal");
    // mpv's hardware decoding interop needs EGL, also on X11.
    if (!qEnvironmentVariableIsSet("QT_XCB_GL_INTEGRATION"))
        qputenv("QT_XCB_GL_INTEGRATION", "xcb_egl");
#endif
    // mpv's embedding API renders through OpenGL.
    QQuickWindow::setGraphicsApi(QSGRendererInterface::OpenGL);
}

void app::configure(QGuiApplication &app)
{
    std::setlocale(LC_NUMERIC, "C");
    app.setApplicationName(QStringLiteral("playt"));
    app.setOrganizationName(QStringLiteral("playt")); // Settings need one.
    app.setApplicationDisplayName(QStringLiteral("Playt"));
    app.setApplicationVersion(QStringLiteral("0.1.0"));
    app.setDesktopFileName(QStringLiteral("io.github.icyfeva.Playt"));
    // Qt refuses images above 256 MB decoded, which large photos exceed.
    QImageReader::setAllocationLimit(2048);
    QFontDatabase::addApplicationFont(
        QStringLiteral(":/qt/qml/Playt/assets/fonts/HankenGrotesk.ttf"));
}

bool app::load(QQmlApplicationEngine &engine)
{
    engine.loadFromModule("Playt", "Main");
    return !engine.rootObjects().isEmpty();
}
