# Архитектура первого прототипа

Статус: **утверждена владельцем 28.12.2026**. Игровые правила — в [GDD.md](GDD.md), здесь только техническое устройство.

## 1. Коротко, без терминов

- Один из игроков создаёт игру, и его компьютер — «судья» (**хост**). Он решает, попал ли удар, кто подобрал предмет и чем кончилось голосование. Остальные присылают просьбы: «я ударила», «я голосую».
- Каждая система живёт в своей папке и общается с другими только через описанные ниже сигналы и функции. Поэтому агенты могут работать параллельно.
- Все числа баланса лежат в отдельных файлах данных. Их можно менять без программирования.

## 2. Технические решения

| Тема | Решение | Причина |
|---|---|---|
| Движок | Godot 4.7.x, GDScript со строгой типизацией | D-01; установлен 4.7.2 |
| Рендер | Forward+ | Нужны эффекты эха и мрачный свет |
| Сеть | Хост-игрок, встроенный multiplayer Godot | GDD §11 |
| Транспорт | ENet сначала, Steam отдельным модулем за `NetTransport` | ENet запускается локально в 3 копиях для автотестов |
| Уровень | Модули комнат + `NavigationRegion3D` | Карта немой строится из тех же данных, что и комнаты |
| Тесты | Собственный небольшой headless-раннер | Без внешних зависимостей |
| Хранение | Git; Git LFS для бинарных ассетов | GDD §11 |

### Проверенное и рискованное

| Факт | Состояние |
|---|---|
| Godot 4.7.2 запускается без окна и открывает ENet-сервер | Проверено 28.12.2026 |
| Export templates 4.7.2 | Берутся из nixpkgs в `.cache/`. Обе сборки проходят, Linux запускается; Windows на реальной машине не проверен |
| Git LFS | Правила в `.gitattributes` есть, сама программа не установлена. **Нельзя коммитить png/glb/wav/ogg, пока её нет** |
| Steam-модуль под Godot 4.7 | **Не подтверждён** → разведка T-004 |
| Голос с кодеком Opus (аддон two-voip) | В каталоге помечен для 4.6, на 4.7 **не проверен** → разведка T-003 |

Запасной путь для голоса: несжатый моно 16 кГц / 16 бит через встроенный `AudioEffectCapture`, около 256 кбит/с на слушателя. Для трёх игроков приемлемо.

Запасной путь для сети: ENet по IP. Друзьям через интернет тогда нужен проброс порта или VPN.

## 3. Папки и владельцы

```
project.godot            Lead
src/contracts/           Lead            роли, фазы, общие типы, шина событий
src/core/                Multiplayer     фазы матча, состояние, запуск и рестарт
src/net/                 Multiplayer     транспорт, лобби, голосовой канал
src/player/              Gameplay        движение, бой, додж, интерактив
src/comms/               Gameplay        метки, жесты, записки (логика)
src/enemy/               Enemy AI        Охотник
src/progression/         Progression     добыча, голосование, улучшения
src/ui/                  UI/UX           меню, HUD, карта, экраны
src/perception/          Technical Artist  эхо, ролевой звук, эффекты
assets/                  Technical Artist
levels/                  Level Design
data/                    Progression     файлы баланса
tests/                   QA              (модульные тесты пишет автор системы)
tools/                   QA              запуск тестов, 3 клиентов, сборки
```

## 4. Кто за что отвечает в сети

| Данные | Решает | Кому отправляется |
|---|---|---|
| Движение игрока | сам игрок; хост проверяет скорость и границы | всем |
| Удар, додж | хост по просьбе игрока | всем: результат |
| Монстр, здоровье, фаза, таймер | хост | всем |
| Метки | хост: роль, КД, видимость | всем |
| Жесты | хост: только немая | немой и глухой |
| Записка | хост: только глухая создаёт | **только двум участникам** |
| Карта | локально из данных уровня | интерфейс только у немой |
| Голос глухой | — | немой и слепой |
| Голос слепой | — | немой (Q-03); глухой не отправляется |
| Голос немой | — | не захватывается вообще |
| Голоса и подбор | хост | всем: результат |

Ограничение: координаты монстра получают все клиенты, иначе не работают звук и столкновения. Слепая не увидит монстра на экране, но взломанный клиент мог бы. Для кооператива друзей это приемлемо.

### Задержка сети и додж
Окно 0,20 с легко «съесть» пингом. Поэтому хост в момент удара монстра ждёт доджа цели ещё на величину её задержки, но не дольше 0,15 с, и сравнивает времена с поправкой. Сами окна из GDD при этом не меняются.

## 5. Фазы матча

```mermaid
stateDiagram-v2
    [*] --> LOBBY
    LOBBY --> HUNT: 3 роли, все готовы
    HUNT --> LOOT: монстр убит
    LOOT --> VOTING: предмет подобран
    VOTING --> VOTING: три разных голоса
    VOTING --> HUNT: выдано, монстры остались
    VOTING --> EVACUATION: выдано, убиты все 3
    EVACUATION --> RESULT: все трое в шлюзе
    HUNT --> RESULT: здоровье 0
    HUNT --> RESULT: время вышло
    LOOT --> RESULT: время вышло
    VOTING --> RESULT: время вышло
    EVACUATION --> RESULT: время вышло
    RESULT --> LOBBY: ещё раз
```

Фазу меняет только `MatchController` на хосте. Пауза при отключении — флаг поверх фазы, а не отдельная фаза (Q-04).

## 6. Интерфейсы между системами

Файлы в `src/contracts/` создаёт Lead в T-002. Менять их можно только через Lead.

```gdscript
enum Role    { NONE, MUTE, DEAF, BLIND }
enum Phase   { LOBBY, HUNT, LOOT, VOTING, EVACUATION, RESULT }
enum Gesture { LEFT, RIGHT, FORWARD, BACK, STOP, FOLLOW }
enum MarkerKind { ROUTE, COMBAT }

# Шина событий: сообщает о том, что УЖЕ произошло. Команд не отдаёт.
signal phase_changed(from: Phase, to: Phase)
signal team_health_changed(current: int, maximum: int)
signal player_attacked(role: Role, hit: bool)
signal player_dodged(role: Role)
signal enemy_windup_started(enemy_id: int, target: Role, duration: float)
signal enemy_attack_resolved(enemy_id: int, target: Role, dodged: bool)
signal enemy_damaged(enemy_id: int, by: Role, amount: int)
signal enemy_died(enemy_id: int, position: Vector3)
signal marker_placed(kind: MarkerKind, position: Vector3, duration: float, cooldown: float)
signal marker_removed(kind: MarkerKind)
signal gesture_shown(gesture: Gesture)
signal note_updated(note_id: int)          # приходит только участникам
signal loot_spawned(loot_id: int, position: Vector3)
signal vote_updated(voted: Array[Role])    # кто проголосовал, без выбора
signal vote_finished(winner: Role)         # NONE = голосуем заново
signal upgrade_applied(role: Role)
signal match_ended(victory: bool, reason: StringName)
```

| Функция (исполняется на хосте) | Владелец | Кто вызывает |
|---|---|---|
| `MatchController.request_phase(phase)` | Multiplayer | Progression |
| `TeamHealth.apply_damage(amount, source_id)` | Multiplayer | Enemy AI |
| `PlayerCombat.try_attack(role, aim)` | Gameplay | ввод игрока |
| `PlayerCombat.resolve_incoming(role, attack) -> bool` | Gameplay | Enemy AI |
| `Enemy.receive_hit(role, damage)` | Enemy AI | Gameplay |
| `Enemy.is_visible_from(point) -> bool` | Enemy AI | Gameplay (метка) |
| `RoleStats.get_value(role, stat) -> float` | Progression | все |
| `LevelInfo.get_rooms() / get_spawn(id) / is_walkable(point)` | Level Design | UI, AI, Core |
| `NoteService.create / reply` | Gameplay | UI |
| `VoteService.cast(role, choice)` | Progression | UI |

Правила:
1. Числа баланса читаются через `RoleStats` или `data/`, в коде их нет.
2. UI ничего не решает: показывает состояние и отправляет просьбы.
3. Любая просьба проверяется на хосте: роль, фаза, КД, дистанция, повтор.
4. Чужую папку напрямую не импортируем, только контракты.

## 7. Восприятие ролей

- **Слепая:** камера не рисует слой монстров, игроков и жестов. Мир почти чёрный; импульс эха — шейдер, который на секунду проявляет контуры геометрии в радиусе. Монстров эхо не показывает: в GDD перечислена только геометрия. Метки рисуются отдельным слоем и дублируются пространственным звуком.
- **Глухая:** шины «Мир» и «Голоса» заглушены, голос товарищей ей вообще не отправляется. Важные события имеют визуальный признак (замах).
- **Немая:** обычные зрение и звук, микрофон не открывается.

## 8. Зависимости

```mermaid
flowchart LR
    C[Контракты - Lead] --> N[Multiplayer]
    C --> L[Level Design]
    N --> G[Gameplay]
    L --> A[Enemy AI]
    G --> A
    A --> P[Progression]
    N --> P
    G --> U[UI/UX]
    P --> U
    G --> T[Technical Artist]
    N --> T
    U --> Q[QA: сквозной матч]
    T --> Q
    P --> Q
```
