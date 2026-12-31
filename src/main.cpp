#include "app.h"

#include <QCommandLineParser>
#include <QDir>
#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QUrl>

int main(int argc, char *argv[])
{
    app::configureEnvironment();
    QGuiApplication qapp(argc, argv);
    app::configure(qapp);

    QCommandLineParser args;
    args.setApplicationDescription(QStringLiteral("Plays videos, shows images."));
    args.addHelpOption();
    args.addVersionOption();
    args.addPositionalArgument(QStringLiteral("file"), QStringLiteral("Video or image to open."));
    args.process(qapp);

    QQmlApplicationEngine engine;
    if (!app::load(engine))
        return 1;

    if (const auto files = args.positionalArguments(); !files.isEmpty()) {
        const QUrl url = QUrl::fromUserInput(files.first(), QDir::currentPath(), QUrl::AssumeLocalFile);
        QMetaObject::invokeMethod(engine.rootObjects().first(), "open", Q_ARG(QUrl, url));
    }
    return qapp.exec();
}
