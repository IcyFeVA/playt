#include "sleepinhibitor.h"

#if defined(Q_OS_LINUX)
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>

static QDBusMessage screenSaverCall(const QString &method)
{
    return QDBusMessage::createMethodCall(QStringLiteral("org.freedesktop.ScreenSaver"),
                                          QStringLiteral("/org/freedesktop/ScreenSaver"),
                                          QStringLiteral("org.freedesktop.ScreenSaver"), method);
}
#endif

SleepInhibitor::~SleepInhibitor()
{
    m_active = false;
    sync();
}

void SleepInhibitor::setActive(bool active)
{
    if (m_active == active)
        return;
    m_active = active;
    sync();
    emit activeChanged();
}

void SleepInhibitor::sync()
{
#if defined(Q_OS_LINUX)
    if (m_pending)
        return; // The reply handler syncs again.
    if (m_active && !m_cookie) {
        auto message = screenSaverCall(QStringLiteral("Inhibit"));
        message << QStringLiteral("playt") << QStringLiteral("Playing video");
        m_pending = true;
        auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(message), this);
        connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher] {
            const QDBusPendingReply<quint32> reply = *watcher;
            watcher->deleteLater();
            m_pending = false;
            if (reply.isError())
                return; // No such service on this desktop.
            m_cookie = reply.value();
            sync();
        });
    } else if (!m_active && m_cookie) {
        auto message = screenSaverCall(QStringLiteral("UnInhibit"));
        message << m_cookie;
        m_cookie = 0;
        QDBusConnection::sessionBus().send(message);
    }
#endif
    // TODO(mac): IOPMAssertionCreateWithName.
}
