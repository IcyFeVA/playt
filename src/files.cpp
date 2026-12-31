#include "files.h"

#include <QCryptographicHash>
#include <QDateTime>
#include <QFileInfo>
#include <QImageReader>
#include <QMimeDatabase>
#include <QSettings>
#include <QStandardPaths>
#include <algorithm>

namespace {
constexpr int kMaxRemembered = 200;
constexpr double kMinDuration = 120; // Short clips always start at the beginning.
constexpr double kMinPosition = 30;

QString statePath()
{
    return QStandardPaths::writableLocation(QStandardPaths::StateLocation) + QStringLiteral("/resume.ini");
}

// Hashed, so the state file is not a readable viewing history.
QString keyFor(const QUrl &url)
{
    return QString::fromLatin1(
        QCryptographicHash::hash(url.toEncoded(), QCryptographicHash::Sha1).toHex());
}
}

QVariantMap Files::inspect(const QUrl &url) const
{
    QVariantMap info{{QStringLiteral("name"), url.fileName()}, {QStringLiteral("kind"), QStringLiteral("video")}};
    if (!url.isLocalFile())
        return info;

    const QString path = url.toLocalFile();
    const QFileInfo file(path);
    if (!file.isFile() || !file.isReadable()) {
        info[QStringLiteral("kind")] = QStringLiteral("missing");
        return info;
    }

    const QString mime = QMimeDatabase().mimeTypeForFile(file).name();
    if (!mime.startsWith(QLatin1String("image/")))
        return info;

    QImageReader reader(path);
    reader.setAutoTransform(true);
    reader.setDecideFormatFromContent(true);
    // Animations are short videos: they get the timeline and the loop.
    if (reader.supportsAnimation() && reader.imageCount() != 1) {
        info[QStringLiteral("animated")] = true;
        return info;
    }

    QSize size = reader.size();
    if (reader.transformation() & QImageIOHandler::TransformationRotate90)
        size.transpose();
    info[QStringLiteral("kind")] = QStringLiteral("image");
    info[QStringLiteral("width")] = std::max(0, size.width());
    info[QStringLiteral("height")] = std::max(0, size.height());
    info[QStringLiteral("vector")] = mime.startsWith(QLatin1String("image/svg"));
    return info;
}

double Files::resumePosition(const QUrl &url) const
{
    const QSettings state(statePath(), QSettings::IniFormat);
    return state.value(keyFor(url) + QStringLiteral("/position"), 0.0).toDouble();
}

void Files::savePosition(const QUrl &url, double position, double duration) const
{
    QSettings state(statePath(), QSettings::IniFormat);
    const QString key = keyFor(url);
    if (duration < kMinDuration || position < kMinPosition || position > duration * 0.95) {
        state.remove(key);
        return;
    }
    state.setValue(key + QStringLiteral("/position"), position);
    state.setValue(key + QStringLiteral("/saved"), QDateTime::currentSecsSinceEpoch());

    QStringList keys = state.childGroups();
    if (keys.size() <= kMaxRemembered)
        return;
    std::ranges::sort(keys, {}, [&](const QString &k) {
        return state.value(k + QStringLiteral("/saved")).toLongLong();
    });
    for (qsizetype i = 0; i < keys.size() - kMaxRemembered; ++i)
        state.remove(keys[i]);
}
