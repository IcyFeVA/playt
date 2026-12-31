#pragma once

#include <QObject>
#include <QQmlEngine>
#include <QUrl>
#include <QVariantMap>

// What a file is, and where the user left off in it.
class Files : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    using QObject::QObject;

    // { kind: "video" | "image" | "missing", name, width, height, vector, animated }
    Q_INVOKABLE QVariantMap inspect(const QUrl &url) const;

    // Seconds to resume from, or 0.
    Q_INVOKABLE double resumePosition(const QUrl &url) const;
    Q_INVOKABLE void savePosition(const QUrl &url, double position, double duration) const;
};
