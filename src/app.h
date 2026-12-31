#pragma once

class QGuiApplication;
class QQmlApplicationEngine;

namespace app {
// Must run before the QGuiApplication exists.
void configureEnvironment();
// Must run after it exists: mpv needs the C numeric locale, which Qt resets.
void configure(QGuiApplication &app);
bool load(QQmlApplicationEngine &engine);
}
