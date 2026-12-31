#pragma once

#include <QObject>
#include <QQmlEngine>

// Keeps the screen awake while `active`.
class SleepInhibitor : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)

public:
    using QObject::QObject;
    ~SleepInhibitor() override;

    bool active() const { return m_active; }
    void setActive(bool active);

signals:
    void activeChanged();

private:
    void sync();

    bool m_active = false;
    bool m_pending = false;
    quint32 m_cookie = 0;
};
