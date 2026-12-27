# CONTINUE — KyoTok Handoff

## Текущее состояние (`main` @ `6c8eb9d`)
- Репозиторий: `https://github.com/KyoMods/KyoTok.git` (ветка `main`).
- Последний пуш кода: `6c8eb9d` (`Mirror side drawer with matte blur and cell reuse fix`).
- Последняя локальная сборка на диске (не в git):
  - `build/theos/KyoTok-48.2.0-inject-only-unsigned.ipa` (SHA-256 `53750b352c42d9ca7a0a78b6373ffd2bf99209943efcb15b5c160f8139f5f990`).
  - Установлена и запущена на iPhone (`00008101-000808263422001E`, iOS `27.0.1`, `pid 71871`).
- **Что НЕ коммитится** (по `.gitignore` и `AGENTS.md`): `.theos/` (4.0 ГБ), `TikTok_48.2.0.ipa` (532 МБ), `build/`, `.build/`, сертификаты и профили. Скрипты `scripts/build-theos.sh` и `scripts/package-ipa.sh` уже отслеживаются в git.

## Что уже работает в `KyoTokLiquidSuite.x`
1. **Фикс зависания при нажатии на `≡`:** добавлен `__thread` re-entrancy guard `KyoTokApplyingDrawer`, убраны мутации `frame` в `layoutSubviews` (вместо них `CGAffineTransformMakeTranslation`), убраны лишние `setNeedsLayout` в `KyoTokDrawerFooterBar -refreshActions`.
2. **Матовое стекло как у стеклянных комментариев:** `UIVisualEffectView` с `UIBlurEffectStyleSystemThickMaterialDark/Light` строго на **`alpha = 1.0`** (на iOS 26/27 `alpha < 1.0` отключает живой backdrop blur!) и мягкий горизонтальный `CAGradientLayer` внутри `blurView.contentView.layer` (`alpha 0.0 → 0.10 → 0.24 → 0.36`, в светлой теме белый `0.0 → 0.38`). `CoreImage` полностью удалён из `Makefile` и `KyoTokLiquidSuite.x`.
3. **Отзеркаливание строк вправо (финальный кадр):**
   - `KyoTokUntransformedRectInAncestor()` читает координаты по `center`/`bounds.size`, игнорируя применённые `transform` (иначе при повторном `layoutSubviews` иконки прятались как шевроны).
   - Иконки стоят **слева от текста** (`[иконка] [текст]`, зазор `12 pt`), правый край текста ровно на `rowW - 22 pt`.
   - Единый размер шрифта **`18.5 pt Medium`** без сжатия (`adjustsFontSizeToFitWidth = NO`) на всех пунктах (включая «Настройки и конфиденциальность») и **`14.5 pt Medium`** для заголовков секций.
   - Фикс реюза ячеек: ровно **один** unconstrained mirror `UILabel` на `rowRoot` (`KyoTokDrawerMirrorLabelKey`), очистка старых сабвью (`KyoTokDrawerMirrorLabelTagKey`) и `%hook TTKProfileMenuCollectionCell -prepareForReuse` (`KyoTokResetDrawerRowView`).
4. **Нижние кнопки `KyoTokDrawerFooterBar`:** высота `54 pt`, радиус `27 pt`, слева тёмная стеклянная капсула `QR | ⚙︎` (`122 pt`), справа розовая акцентная пилюля `KyoTok` (`148 pt`, `16.5 pt Semibold`).

## Что осталось сломанным / не проверено
1. **Анимация открытия боковой шторки (`Профиль → ≡`):**
   - Пользователь отметил, что при выезде элементы/выравнивание выглядят криво (как на скринах во время анимации), хотя в финальном кадре всё ровно.
   - Обёртка `[UIView performWithoutAnimation:^{ [CATransaction begin]; [CATransaction setDisableActions:YES]; ... }]` и `[cvEarly layoutIfNeeded]` на `isFirstHost` уже добавлены.
   - **Точные факты из живого лога (`pid 71871`, `17:44:46`):**
     - Реальная иерархия строки в `IGListCollectionView`: `UILabel(0GR) -> UIView(1GR) -> TTKProfileMenuCollectionCell(0GR) -> IGListCollectionView(15GR) -> TTKCVStack(0GR)` (промежуточного `TTKProfileMenuCell` в этом дереве нет!).
     - На `17:44:46.446` (`didMoveToWindow`) `rowSkip match icon=0` для нескольких ячеек, включая `Настройки и конфиденциальность` (`row=331.667×70`, т.к. TikTok нативно переносит её в 2 строки до появления иконки).
     - На `17:44:46.452` сработал `rowApply` для `Кошелек`..`TikTok Studio` (`outerX=390.0`).
     - На `17:44:46.460` (`first=1`, `frame={{390, 0}, {331.5, 844}}`, `winX=390.0`, `anim=0`, ещё **ДО** старта анимации!) ячейки `drawerCell[1,2,3,5]` **уже** имели `mHid=0` и `mFrame` с `maxX = 309.67`.
     - На `17:44:46.489` (`first=0`, `frame={{58.5, 0}, {331.5, 844}}`, `winX=58.5`, `anim=1`) TikTok запускает анимацию на `TTKCVStack`.
     - **Что проверить первым делом:**
       - Перезаписать `midY`/видимость и проверить поведение `Настройки и конфиденциальность` (у нас `applyCount < 10` не дошёл до 6-й строки в логе!).
       - Проверить поведение при **повторном** открытии/закрытии `≡` (не сбрасывает ли `prepareForReuse` или повторный layout `mirror`/иконку на 1 кадр во время `anim=1`).
       - Проверить, не мешает ли жёсткий левый край `slidingHost` / движение `QR | ⚙︎` во время анимации выезда (`TTKCVStack` едет целиком с `x=390` на `x=58.5`, вместе с `slidingHost` и `footer`, выдвинутыми на `-58.5 pt`).
2. **Временные диагностические `os_log`-пробы** (убрать перед финальным релизом!):
   - `KyoTokLiquidSuite.x`: `rowSkip size=`, `rowSkip match`, `rowApply`, `drawerApply` (`sibs=[...]`), `drawerCell[...]`, `drawer chain=`, `KyoTokLogRowAncestorMatching(...)`, `profile top-right tap`.
3. **Отложенные задачи (из предыдущей сессии):**
   - Градиентное кольцо сторис вокруг волнистых (`wavy`) аватаров в ленте для авторов с активными сторис.
   - По желанию пользователя решить, хранить ли большие файлы (`TikTok_48.2.0.ipa` / готовый `KyoTok.dylib`) в GitHub Releases или оставлять локально.

## Как быстро продолжить
1. Сборка unsigned IPA:
   ```bash
   ./scripts/package-ipa.sh
   ```
2. Подпись и установка на подключённый iPhone (`zsign` + `pymobiledevice3`):
   - Сертификат/профиль: `~/Desktop/00008101-000808263422001E.p12` и `.mobileprovision` (пароль НЕ коммитить).
   - После установки удалить `/tmp/kyo-signed.ipa` и проверить запуск:
     ```bash
     idevicesyslog -m "KyoTok"
     ```
3. Сначала подтвердить на свежем скриншоте/видео **текущей** сборки (`pid 71871`), что именно «криво» при выезде `≡` (строка «Настройки», все строки, или смещение `slidingHost`/`footer`).
4. Дофиксить точечно, убрать все временные `os_log`-пробы, пересобрать, проверить на устройстве, закоммитить и запушить в `origin/main`.
