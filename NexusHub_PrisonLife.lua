--[[
    Nexus Hub — Prison Life (Rayfield)
    ----------------------------------
    Features:
      • Silent Aim: bullets fly to a killable enemy; camera/crosshair stay
        still. Default range is 5000 studs (whole map), walls are ignored.
        Targets only enemies without a ForceField. As a Guard or Criminal,
        targets Inmates marked Hostile, Trespassing, EnteredArmory,
        EquippedHostileTool or PunchedSomeone; innocent inmates are skipped.
      • Target modes: Nearest enemy (closest to you) or Closest to crosshair
        (the enemy you are aiming at when you shoot).
      • Realism: miss chance 0–100% (0 = always hit, 100 = always miss; a
        miss still flies toward the target and passes just beside/past him).
      • Player ESP: Highlight + name, team, distance and health.
      • Settings are saved in the executor workspace and restored after restart.
      • Safety: the script does NOT call RequestTeamChange, ArrestPlayer,
        meleeEvent or other honeypot remotes. It only intercepts the normal
        ShootEvent that the game already fires on every shot.

    Usage: paste into an executor (Infinite Yield / Delta / Xeno / Real / Solara)
    in Prison Life. RightShift hides/shows the menu.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local MarketplaceService = game:GetService("MarketplaceService")
local HttpService = game:GetService("HttpService")

local LocalPlayer = Players.LocalPlayer
local IS_MOBILE = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local DEFAULT_TARGET_MODE = IS_MOBILE and "crosshair" or "nearest"
local TARGET_INTERVAL = IS_MOBILE and 0.08 or 0.05
local STATUS_INTERVAL = IS_MOBILE and 0.5 or 0.25
local ESP_INTERVAL = IS_MOBILE and 0.25 or 0.12

local Locales = {
    en = {
        tab_aim = "Aimbot", tab_esp = "ESP", tab_items = "Items", tab_safety = "Safety",
        sec_silent = "Silent Aim",
        p_how_t = "How it works",
        p_how_c = "Bullets fly to a killable enemy through the normal ShootEvent. Visual tracers follow the target. ForceField and innocent Inmates are skipped.",
        tog_aim = "Enable aimbot",
        sl_miss = "Miss chance",
        p_miss_t = "Miss chance",
        p_miss_c = "0% — always hit. 100% — always miss: the bullet still flies toward the enemy and passes beside/past him.",
        dd_miss_weapon = "Exception",
        dd_miss_add = "Add weapon exception",
        opt_miss_add = "Add weapon...",
        btn_miss_remove = "Remove exception",
        lbl_miss_list = "Exceptions",
        lbl_miss_none = "none",
        opt_miss_none = "No exception",
        sl_weapon_miss = "Weapon miss chance",
        p_miss_exc_t = "Per-weapon miss chance",
        p_miss_exc_c = "Choose a weapon in the list to add an exception, select it to set its own miss chance, or delete it. Other weapons use the global value.",
        sl_dist = "Max distance",
        dd_target = "Target mode",
        opt_nearest = "Nearest enemy",
        opt_crosshair = "Closest to crosshair",
        tog_visible = "Visible targets only",
        dd_part = "Hit part",
        opt_body = "Body", opt_head = "Head", opt_random = "Random",
        lbl_target = "Target: —",
        btn_check = "Check current target",
        nf_t = "Target found", nf_c = "%s | %d studs | %s",
        nn_t = "No target", nn_c = "No suitable enemy in range and line of sight.",
        sec_esp = "Player ESP",
        p_esp_t = "ESP / Highlight",
        p_esp_c = "Client-side only: Highlight + name, team, distance and health. No remote events.",
        tog_esp = "Player ESP", tog_names = "Names and distance", tog_health = "Health bar",
        tog_walls = "Visible through walls", tog_allies = "Show allies", sl_espdist = "ESP distance",
        sec_items = "Item pickup",
        p_items_t = "Silent pickup",
        p_items_c = "Takes map items silently: teleports under the giver, picks it up and returns. Only your team's items and owned gamepasses.",
        dd_item = "Item to take", btn_take = "Take item",
        sec_auto = "Auto pickup",
        tog_auto_sel = "Auto pickup selected item",
        tog_auto_weapons = "Auto pickup weapons",
        tog_auto_key = "Auto pickup key card",
        tog_auto_pistol = "Auto pickup pistol (M9)",
        tog_auto_taser = "Auto pickup Taser & Handcuffs",
        tog_auto_melee = "Auto pickup melee",
        tog_auto_keycard = "Auto pickup key card",
        tog_auto_shield = "Auto pickup Riot Shield",
        tog_auto_c4 = "Auto pickup C4",
        tog_auto_food = "Auto pickup food",
        ni_missing_t = "Item not found", ni_missing_c = "This item is not on the map right now.",
        ni_requested_t = "Pickup sent", ni_requested_c = "Item found: %s. Pickup request sent.",
        ni_got_t = "Item taken", ni_got_c = "Picked up: %s",
        ni_failed_t = "Pickup failed", ni_failed_c = "Server did not give the item (too far or not allowed).",
        ni_have_t = "Already have item", ni_have_c = "You already have: %s",
        it_mp5 = "MP5", it_remington = "Remington 870", it_ak = "AK-47", it_m4 = "M4A1",
        it_fal = "FAL", it_m700 = "M700", it_revolver = "Revolver", it_m9 = "M9 (pistol)",
        it_shield = "Riot Shield", it_keycard = "Key card", it_taser = "Taser",
        it_handcuffs = "Handcuffs", it_knife = "Crude Knife", it_hammer = "Hammer", it_c4 = "C4 Explosive",
        it_food = "Cafeteria food", it_soda = "Soda",
        p_save_t = "Settings saving",
        p_save_c = "Settings are saved to NexusHub/PrisonLife.rfld and restored after restart.",
        p_lang_t = "Language", p_lang_c = "Account language: %s (%s).",
        sec_safety = "Safety rules",
        p_safe_t = "What the script does NOT do",
        p_safe_c = "No RequestTeamChange, ArrestPlayer, meleeEvent or other honeypot remotes. Only normal ShootEvent and item pickup remotes.",
        p_ban_t = "How to reduce ban risk",
        p_ban_c = "Keep miss chance at 20–40% and don't leave aimbot on all the time.",
        btn_panic = "Panic: disable aimbot", np_t = "Aimbot disabled", np_c = "ESP remains enabled.",
        btn_reset = "Reset stuck gun", nr_t = "Gun state reset", nr_c = "Shooting flag cleared. Re-equip your weapon.",
        btn_close = "Disable everything and close menu",
        st_off = "Target: — (aimbot disabled)", st_none = "Target: none in range/line of sight",
        st_fmt = "Target: %s | %d studs | %s",
        n_loaded_t = "Nexus Hub",
        n_loaded_c1 = "Menu loaded. RightShift hides/shows it. Aimbot enabled, 0% miss chance.",
        n_loaded_c2 = "Menu loaded. RightShift hides/shows it. Aimbot enabled, 0% miss chance (tracers not intercepted).",
        n_unavail_t = "Aimbot unavailable",
        n_unavail_c1 = "ShootEvent not found in this game. ESP and menu still work.",
        n_unavail_c2 = "Executor does not support hookmetamethod/newcclosure. ESP still works.",
    },
    ru = {
        tab_aim = "Аимбот", tab_esp = "Подсветка", tab_items = "Предметы", tab_safety = "Безопасность",
        sec_silent = "Silent Aim",
        p_how_t = "Как это работает",
        p_how_c = "Пули летят в убиваемого врага через штатный ShootEvent. Визуальные трассеры тоже идут в цель. ForceField и невиновные заключённые пропускаются.",
        tog_aim = "Включить аимбот",
        sl_miss = "Шанс промаха",
        p_miss_t = "Шанс промаха",
        p_miss_c = "0% — всегда в цель. 100% — всегда мимо: пуля всё равно летит в сторону врага и проходит рядом/мимо него.",
        dd_miss_weapon = "Исключение",
        dd_miss_add = "Добавить оружие-исключение",
        opt_miss_add = "Добавить оружие...",
        btn_miss_remove = "Удалить исключение",
        lbl_miss_list = "Исключения",
        lbl_miss_none = "нет",
        opt_miss_none = "Нет исключения",
        sl_weapon_miss = "Личный шанс промаха",
        p_miss_exc_t = "Личный шанс для оружия",
        p_miss_exc_c = "Выбери оружие в списке, чтобы добавить исключение, выбери его для личного шанса промаха или удали. Остальные используют общее значение.",
        sl_dist = "Макс. дистанция",
        dd_target = "Режим цели",
        opt_nearest = "Ближайший враг",
        opt_crosshair = "Ближайший к прицелу",
        tog_visible = "Только видимые цели",
        dd_part = "Часть тела",
        opt_body = "Корпус", opt_head = "Голова", opt_random = "Случайно",
        lbl_target = "Цель: —",
        btn_check = "Проверить текущую цель",
        nf_t = "Цель найдена", nf_c = "%s | %d studs | %s",
        nn_t = "Цели нет", nn_c = "Нет подходящего врага в радиусе и зоне видимости.",
        sec_esp = "Подсветка игроков",
        p_esp_t = "ESP / Highlight",
        p_esp_c = "Только клиент: Highlight + имя, команда, дистанция и здоровье. Без remote-событий.",
        tog_esp = "Подсветка игроков", tog_names = "Имена и дистанция", tog_health = "Полоска здоровья",
        tog_walls = "Видно через стены", tog_allies = "Показывать союзников", sl_espdist = "Дистанция подсветки",
        sec_items = "Подбор предметов",
        p_items_t = "Тихий подбор",
        p_items_c = "Тихо подбирает предметы с карты: уходит под гейвер, забирает предмет и возвращается. Только оружие своей команды и купленные геймпассы.",
        dd_item = "Предмет для подбора", btn_take = "Взять предмет",
        sec_auto = "Автоподбор",
        tog_auto_sel = "Автоподбор выбранного предмета",
        tog_auto_weapons = "Автоподбор оружия",
        tog_auto_key = "Автоподбор ключ-карты",
        tog_auto_pistol = "Автоподбор пистолета (M9)",
        tog_auto_taser = "Автоподбор тазера и наручников",
        tog_auto_melee = "Автоподбор ближнего боя",
        tog_auto_keycard = "Автоподбор ключ-карты",
        tog_auto_shield = "Автоподбор щита",
        tog_auto_c4 = "Автоподбор C4",
        tog_auto_food = "Автоподбор еды",
        ni_missing_t = "Предмет не найден", ni_missing_c = "Этого предмета сейчас нет на карте.",
        ni_requested_t = "Запрос отправлен", ni_requested_c = "Предмет найден: %s. Запрос на подбор отправлен.",
        ni_got_t = "Предмет взят", ni_got_c = "Подобран: %s",
        ni_failed_t = "Не удалось подобрать", ni_failed_c = "Сервер не выдал предмет (далеко или нельзя).",
        ni_have_t = "Предмет уже есть", ni_have_c = "У тебя уже есть: %s",
        it_mp5 = "MP5", it_remington = "Remington 870", it_ak = "AK-47", it_m4 = "M4A1",
        it_fal = "FAL", it_m700 = "M700", it_revolver = "Револьвер", it_m9 = "M9 (пистолет)",
        it_shield = "Щит", it_keycard = "Ключ-карта", it_taser = "Тазер",
        it_handcuffs = "Наручники", it_knife = "Нож", it_hammer = "Молоток", it_c4 = "C4",
        it_food = "Еда в столовке", it_soda = "Газировка",
        p_save_t = "Сохранение настроек",
        p_save_c = "Настройки сохраняются в NexusHub/PrisonLife.rfld и восстанавливаются после перезапуска.",
        p_lang_t = "Язык", p_lang_c = "Язык аккаунта: %s (%s).",
        sec_safety = "Правила безопасности",
        p_safe_t = "Что скрипт НЕ делает",
        p_safe_c = "Никаких RequestTeamChange, ArrestPlayer, meleeEvent и других honeypot-remote. Только штатный ShootEvent и remote подбора предметов.",
        p_ban_t = "Как снизить риск бана",
        p_ban_c = "Держи шанс промаха 20–40% и не оставляй аимбот включённым постоянно.",
        btn_panic = "Паника: выключить аимбот", np_t = "Аимбот выключен", np_c = "Подсветка осталась включённой.",
        btn_reset = "Сбросить зависание оружия", nr_t = "Оружие сброшено", nr_c = "Флаг стрельбы сброшен. Переэкипируй оружие.",
        btn_close = "Выключить всё и закрыть меню",
        st_off = "Цель: — (аимбот выключен)", st_none = "Цель: нет в радиусе/видимости",
        st_fmt = "Цель: %s | %d studs | %s",
        n_loaded_t = "Nexus Hub",
        n_loaded_c1 = "Меню загружено. RightShift — скрыть/показать. Аимбот включён, шанс промаха 0%.",
        n_loaded_c2 = "Меню загружено. RightShift — скрыть/показать. Аимбот включён, шанс промаха 0% (трассеры не перехвачены).",
        n_unavail_t = "Аимбот недоступен",
        n_unavail_c1 = "ShootEvent не найден в этой игре. ESP и меню работают.",
        n_unavail_c2 = "Executor не поддерживает hookmetamethod/newcclosure. ESP работает.",
    },
    es = {
        tab_aim = "Aimbot", tab_esp = "ESP", tab_items = "Objetos", tab_safety = "Seguridad",
        sec_silent = "Silent Aim",
        p_how_t = "Cómo funciona",
        p_how_c = "Las balas van al enemigo eliminable mediante ShootEvent. Los trazadores visuales siguen el objetivo. Se omiten ForceField y presos inocentes.",
        tog_aim = "Activar aimbot",
        sl_miss = "Probabilidad de fallo",
        p_miss_t = "Probabilidad de fallo",
        p_miss_c = "0% — siempre acierta. 100% — siempre falla: la bala sigue yendo hacia el enemigo y pasa a su lado.",
        dd_miss_weapon = "Excepción",
        dd_miss_add = "Añadir arma de excepción",
        opt_miss_add = "Añadir arma...",
        btn_miss_remove = "Borrar excepción",
        lbl_miss_list = "Excepciones",
        lbl_miss_none = "ninguna",
        opt_miss_none = "Sin excepción",
        sl_weapon_miss = "Fallo del arma",
        p_miss_exc_t = "Fallo por arma",
        p_miss_exc_c = "Elige un arma en la lista para añadir una excepción, selecciónala para su propio fallo o bórrala. Las demás usan el valor global.",
        sl_dist = "Distancia máx.",
        dd_target = "Modo de objetivo",
        opt_nearest = "Enemigo más cercano",
        opt_crosshair = "Más cercano a la mira",
        tog_visible = "Solo objetivos visibles",
        dd_part = "Parte del cuerpo",
        opt_body = "Cuerpo", opt_head = "Cabeza", opt_random = "Aleatorio",
        lbl_target = "Objetivo: —",
        btn_check = "Comprobar objetivo actual",
        nf_t = "Objetivo encontrado", nf_c = "%s | %d studs | %s",
        nn_t = "Sin objetivo", nn_c = "No hay enemigo adecuado en alcance y línea de visión.",
        sec_esp = "ESP de jugadores",
        p_esp_t = "ESP / Highlight",
        p_esp_c = "Solo cliente: Highlight + nombre, equipo, distancia y salud. Sin eventos remotos.",
        tog_esp = "ESP de jugadores", tog_names = "Nombres y distancia", tog_health = "Barra de salud",
        tog_walls = "Visible a través de paredes", tog_allies = "Mostrar aliados", sl_espdist = "Distancia ESP",
        sec_items = "Recoger objetos",
        p_items_t = "Recogida silenciosa",
        p_items_c = "Recoge objetos del mapa en silencio: se teletransporta bajo el giver, lo toma y vuelve. Solo objetos de tu equipo y pases comprados.",
        dd_item = "Objeto a tomar", btn_take = "Tomar objeto",
        sec_auto = "Recogida automática",
        tog_auto_sel = "Auto recoger objeto seleccionado",
        tog_auto_weapons = "Auto recoger armas",
        tog_auto_key = "Auto recoger tarjeta",
        tog_auto_pistol = "Auto recoger pistola (M9)",
        tog_auto_taser = "Auto recoger Taser y esposas",
        tog_auto_melee = "Auto recoger cuerpo a cuerpo",
        tog_auto_keycard = "Auto recoger tarjeta",
        tog_auto_shield = "Auto recoger escudo antidisturbios",
        tog_auto_c4 = "Auto recoger C4",
        tog_auto_food = "Recoger comida automáticamente",
        ni_missing_t = "Objeto no encontrado", ni_missing_c = "Este objeto no está en el mapa ahora.",
        ni_requested_t = "Recogida enviada", ni_requested_c = "Objeto encontrado: %s. Solicitud enviada.",
        ni_got_t = "Objeto tomado", ni_got_c = "Recogido: %s",
        ni_failed_t = "Recogida fallida", ni_failed_c = "El servidor no dio el objeto (muy lejos o no permitido).",
        ni_have_t = "Ya tienes el objeto", ni_have_c = "Ya tienes: %s",
        it_mp5 = "MP5", it_remington = "Remington 870", it_ak = "AK-47", it_m4 = "M4A1",
        it_fal = "FAL", it_m700 = "M700", it_revolver = "Revólver", it_m9 = "M9 (pistola)",
        it_shield = "Escudo", it_keycard = "Tarjeta", it_taser = "Taser",
        it_handcuffs = "Esposas", it_knife = "Cuchillo", it_hammer = "Martillo", it_c4 = "C4",
        it_food = "Comida de la cafetería", it_soda = "Refresco",
        p_save_t = "Guardar ajustes",
        p_save_c = "Los ajustes se guardan en NexusHub/PrisonLife.rfld y se restauran al reiniciar.",
        p_lang_t = "Idioma", p_lang_c = "Idioma de la cuenta: %s (%s).",
        sec_safety = "Reglas de seguridad",
        p_safe_t = "Lo que el script NO hace",
        p_safe_c = "No usa RequestTeamChange, ArrestPlayer, meleeEvent ni otros remotos honeypot. Solo ShootEvent y remotos de recogida.",
        p_ban_t = "Cómo reducir el riesgo de ban",
        p_ban_c = "Mantén el fallo en 20–40% y no dejes el aimbot siempre activo.",
        btn_panic = "Pánico: desactivar aimbot", np_t = "Aimbot desactivado", np_c = "El ESP sigue activo.",
        btn_reset = "Reiniciar arma bloqueada", nr_t = "Arma reiniciada", nr_c = "Disparo reiniciado. Vuelve a equipar el arma.",
        btn_close = "Desactivar todo y cerrar menú",
        st_off = "Objetivo: — (aimbot desactivado)", st_none = "Objetivo: ninguno en alcance/visión",
        st_fmt = "Objetivo: %s | %d studs | %s",
        n_loaded_t = "Nexus Hub",
        n_loaded_c1 = "Menú cargado. RightShift lo oculta/muestra. Aimbot activo, 0% de fallo.",
        n_loaded_c2 = "Menú cargado. RightShift lo oculta/muestra. Aimbot activo, 0% de fallo (trazadores no interceptados).",
        n_unavail_t = "Aimbot no disponible",
        n_unavail_c1 = "ShootEvent no encontrado en este juego. ESP y menú siguen funcionando.",
        n_unavail_c2 = "El executor no soporta hookmetamethod/newcclosure. El ESP sigue funcionando.",
    },
    pt = {
        tab_aim = "Aimbot", tab_esp = "ESP", tab_items = "Itens", tab_safety = "Segurança",
        sec_silent = "Silent Aim",
        p_how_t = "Como funciona",
        p_how_c = "As balas vão ao inimigo eliminável pelo ShootEvent. Os traçadores visuais seguem o alvo. ForceField e presos inocentes são ignorados.",
        tog_aim = "Ativar aimbot",
        sl_miss = "Chance de erro",
        p_miss_t = "Chance de erro",
        p_miss_c = "0% — sempre acerta. 100% — sempre erra: a bala ainda vai em direção ao inimigo e passa ao lado dele.",
        dd_miss_weapon = "Exceção",
        dd_miss_add = "Adicionar arma de exceção",
        opt_miss_add = "Adicionar arma...",
        btn_miss_remove = "Remover exceção",
        lbl_miss_list = "Exceções",
        lbl_miss_none = "nenhuma",
        opt_miss_none = "Sem exceção",
        sl_weapon_miss = "Erro da arma",
        p_miss_exc_t = "Erro por arma",
        p_miss_exc_c = "Escolha uma arma na lista para adicionar uma exceção, selecione-a para o erro próprio ou remova. As outras usam o valor global.",
        sl_dist = "Distância máx.",
        dd_target = "Modo de alvo",
        opt_nearest = "Inimigo mais próximo",
        opt_crosshair = "Mais próximo da mira",
        tog_visible = "Apenas alvos visíveis",
        dd_part = "Parte do corpo",
        opt_body = "Corpo", opt_head = "Cabeça", opt_random = "Aleatório",
        lbl_target = "Alvo: —",
        btn_check = "Verificar alvo atual",
        nf_t = "Alvo encontrado", nf_c = "%s | %d studs | %s",
        nn_t = "Sem alvo", nn_c = "Nenhum inimigo adequado no alcance e linha de visão.",
        sec_esp = "ESP de jogadores",
        p_esp_t = "ESP / Highlight",
        p_esp_c = "Somente cliente: Highlight + nome, equipe, distância e vida. Sem eventos remotos.",
        tog_esp = "ESP de jogadores", tog_names = "Nomes e distância", tog_health = "Barra de vida",
        tog_walls = "Visível através de paredes", tog_allies = "Mostrar aliados", sl_espdist = "Distância do ESP",
        sec_items = "Pegar itens",
        p_items_t = "Coleta silenciosa",
        p_items_c = "Pega itens do mapa em silêncio: teleporta para baixo do giver, pega e volta. Só itens do seu time e passes comprados.",
        dd_item = "Item para pegar", btn_take = "Pegar item",
        sec_auto = "Coleta automática",
        tog_auto_sel = "Auto pegar item selecionado",
        tog_auto_weapons = "Auto pegar armas",
        tog_auto_key = "Auto pegar cartão",
        tog_auto_pistol = "Auto pegar pistola (M9)",
        tog_auto_taser = "Auto pegar Taser e algemas",
        tog_auto_melee = "Auto pegar corpo a corpo",
        tog_auto_keycard = "Auto pegar cartão",
        tog_auto_shield = "Auto pegar escudo",
        tog_auto_c4 = "Auto pegar C4",
        tog_auto_food = "Coletar comida automaticamente",
        ni_missing_t = "Item não encontrado", ni_missing_c = "Este item não está no mapa agora.",
        ni_requested_t = "Coleta enviada", ni_requested_c = "Item encontrado: %s. Pedido de coleta enviado.",
        ni_got_t = "Item pego", ni_got_c = "Pego: %s",
        ni_failed_t = "Falha ao pegar", ni_failed_c = "O servidor não entregou o item (longe demais ou não permitido).",
        ni_have_t = "Já tem o item", ni_have_c = "Você já tem: %s",
        it_mp5 = "MP5", it_remington = "Remington 870", it_ak = "AK-47", it_m4 = "M4A1",
        it_fal = "FAL", it_m700 = "M700", it_revolver = "Revólver", it_m9 = "M9 (pistola)",
        it_shield = "Escudo", it_keycard = "Cartão", it_taser = "Taser",
        it_handcuffs = "Algemas", it_knife = "Faca", it_hammer = "Martelo", it_c4 = "C4",
        it_food = "Comida da cafeteria", it_soda = "Refrigerante",
        p_save_t = "Salvar ajustes",
        p_save_c = "Os ajustes são salvos em NexusHub/PrisonLife.rfld e restaurados ao reiniciar.",
        p_lang_t = "Idioma", p_lang_c = "Idioma da conta: %s (%s).",
        sec_safety = "Regras de segurança",
        p_safe_t = "O que o script NÃO faz",
        p_safe_c = "Não usa RequestTeamChange, ArrestPlayer, meleeEvent nem outros remotos honeypot. Só ShootEvent e remotos de coleta.",
        p_ban_t = "Como reduzir o risco de ban",
        p_ban_c = "Mantenha a chance de erro em 20–40% e não deixe o aimbot ligado o tempo todo.",
        btn_panic = "Pânico: desligar aimbot", np_t = "Aimbot desligado", np_c = "O ESP continua ativo.",
        btn_reset = "Resetar arma travada", nr_t = "Arma resetada", nr_c = "Flag de disparo limpa. Equipe a arma novamente.",
        btn_close = "Desligar tudo e fechar menu",
        st_off = "Alvo: — (aimbot desligado)", st_none = "Alvo: nenhum no alcance/visão",
        st_fmt = "Alvo: %s | %d studs | %s",
        n_loaded_t = "Nexus Hub",
        n_loaded_c1 = "Menu carregado. RightShift oculta/mostra. Aimbot ativo, 0% de erro.",
        n_loaded_c2 = "Menu carregado. RightShift oculta/mostra. Aimbot ativo, 0% de erro (traçadores não interceptados).",
        n_unavail_t = "Aimbot indisponível",
        n_unavail_c1 = "ShootEvent não encontrado neste jogo. ESP e menu continuam funcionando.",
        n_unavail_c2 = "O executor não suporta hookmetamethod/newcclosure. O ESP continua funcionando.",
    },
    fr = {
        tab_aim = "Aimbot", tab_esp = "ESP", tab_items = "Objets", tab_safety = "Sécurité",
        sec_silent = "Silent Aim",
        p_how_t = "Comment ça marche",
        p_how_c = "Les balles vont vers l'ennemi tuable via ShootEvent. Les traceurs visuels suivent la cible. ForceField et prisonniers innocents sont ignorés.",
        tog_aim = "Activer l'aimbot",
        sl_miss = "Chance de rater",
        p_miss_t = "Chance de rater",
        p_miss_c = "0% — touche toujours. 100% — rate toujours : la balle va quand même vers l'ennemi et passe à côté.",
        dd_miss_weapon = "Exception",
        dd_miss_add = "Ajouter une arme exception",
        opt_miss_add = "Ajouter une arme...",
        btn_miss_remove = "Supprimer l'exception",
        lbl_miss_list = "Exceptions",
        lbl_miss_none = "aucune",
        opt_miss_none = "Aucune exception",
        sl_weapon_miss = "Chance de rater de l'arme",
        p_miss_exc_t = "Chance de rater par arme",
        p_miss_exc_c = "Choisis une arme dans la liste pour ajouter une exception, sélectionne-la pour sa propre chance de rater ou supprime-la. Les autres utilisent la valeur globale.",
        sl_dist = "Distance max",
        dd_target = "Mode de cible",
        opt_nearest = "Ennemi le plus proche",
        opt_crosshair = "Le plus proche du viseur",
        tog_visible = "Cibles visibles uniquement",
        dd_part = "Partie du corps",
        opt_body = "Corps", opt_head = "Tête", opt_random = "Aléatoire",
        lbl_target = "Cible : —",
        btn_check = "Vérifier la cible actuelle",
        nf_t = "Cible trouvée", nf_c = "%s | %d studs | %s",
        nn_t = "Aucune cible", nn_c = "Aucun ennemi valable à portée et en ligne de vue.",
        sec_esp = "ESP des joueurs",
        p_esp_t = "ESP / Highlight",
        p_esp_c = "Côté client uniquement : Highlight + nom, équipe, distance et vie. Aucun événement distant.",
        tog_esp = "ESP des joueurs", tog_names = "Noms et distance", tog_health = "Barre de vie",
        tog_walls = "Visible à travers les murs", tog_allies = "Afficher les alliés", sl_espdist = "Distance ESP",
        sec_items = "Ramassage d'objets",
        p_items_t = "Ramassage silencieux",
        p_items_c = "Prend les objets de la carte en silence : se téléporte sous le giver, prend l'objet et revient. Seulement les objets de ton équipe et les gamepasses achetés.",
        dd_item = "Objet à prendre", btn_take = "Prendre l'objet",
        sec_auto = "Ramassage auto",
        tog_auto_sel = "Auto ramasser l'objet sélectionné",
        tog_auto_weapons = "Auto ramasser les armes",
        tog_auto_key = "Auto ramasser la carte",
        tog_auto_pistol = "Auto ramasser le pistolet (M9)",
        tog_auto_taser = "Auto ramasser Taser et menottes",
        tog_auto_melee = "Auto ramasser le corps à corps",
        tog_auto_keycard = "Récupération auto de la carte",
        tog_auto_shield = "Auto ramasser le bouclier",
        tog_auto_c4 = "Auto ramasser le C4",
        tog_auto_food = "Ramasser la nourriture automatiquement",
        ni_missing_t = "Objet introuvable", ni_missing_c = "Cet objet n'est pas sur la carte actuellement.",
        ni_requested_t = "Ramassage envoyé", ni_requested_c = "Objet trouvé : %s. Demande envoyée.",
        ni_got_t = "Objet pris", ni_got_c = "Ramassé : %s",
        ni_failed_t = "Échec du ramassage", ni_failed_c = "Le serveur n'a pas donné l'objet (trop loin ou interdit).",
        ni_have_t = "Objet déjà possédé", ni_have_c = "Tu as déjà : %s",
        it_mp5 = "MP5", it_remington = "Remington 870", it_ak = "AK-47", it_m4 = "M4A1",
        it_fal = "FAL", it_m700 = "M700", it_revolver = "Revolver", it_m9 = "M9 (pistolet)",
        it_shield = "Bouclier", it_keycard = "Carte", it_taser = "Taser",
        it_handcuffs = "Menottes", it_knife = "Couteau", it_hammer = "Marteau", it_c4 = "C4",
        it_food = "Nourriture de la cantine", it_soda = "Soda",
        p_save_t = "Sauvegarde des réglages",
        p_save_c = "Les réglages sont sauvegardés dans NexusHub/PrisonLife.rfld et restaurés au redémarrage.",
        p_lang_t = "Langue", p_lang_c = "Langue du compte : %s (%s).",
        sec_safety = "Règles de sécurité",
        p_safe_t = "Ce que le script NE fait PAS",
        p_safe_c = "Aucun RequestTeamChange, ArrestPlayer, meleeEvent ou autre remote honeypot. Seulement ShootEvent et les remotes de ramassage.",
        p_ban_t = "Comment réduire le risque de ban",
        p_ban_c = "Garde 20–40% de chance de rater et ne laisse pas l'aimbot allumé en permanence.",
        btn_panic = "Panique : désactiver l'aimbot", np_t = "Aimbot désactivé", np_c = "L'ESP reste activé.",
        btn_reset = "Réinitialiser l'arme bloquée", nr_t = "Arme réinitialisée", nr_c = "Tir réinitialisé. Rééquipe ton arme.",
        btn_close = "Tout désactiver et fermer le menu",
        st_off = "Cible : — (aimbot désactivé)", st_none = "Cible : aucune à portée/vue",
        st_fmt = "Cible : %s | %d studs | %s",
        n_loaded_t = "Nexus Hub",
        n_loaded_c1 = "Menu chargé. RightShift pour afficher/masquer. Aimbot activé, 0% de raté.",
        n_loaded_c2 = "Menu chargé. RightShift pour afficher/masquer. Aimbot activé, 0% de raté (traceurs non interceptés).",
        n_unavail_t = "Aimbot indisponible",
        n_unavail_c1 = "ShootEvent introuvable dans ce jeu. ESP et menu fonctionnent.",
        n_unavail_c2 = "L'executor ne supporte pas hookmetamethod/newcclosure. L'ESP fonctionne.",
    },
    de = {
        tab_aim = "Aimbot", tab_esp = "ESP", tab_items = "Items", tab_safety = "Sicherheit",
        sec_silent = "Silent Aim",
        p_how_t = "So funktioniert es",
        p_how_c = "Kugeln fliegen per ShootEvent zum tötbaren Gegner. Visuelle Leuchtspuren folgen dem Ziel. ForceField und unschuldige Häftlinge werden ignoriert.",
        tog_aim = "Aimbot aktivieren",
        sl_miss = "Fehlschusschance",
        p_miss_t = "Fehlschusschance",
        p_miss_c = "0% — trifft immer. 100% — verfehlt immer: die Kugel fliegt trotzdem zum Gegner und zieht knapp vorbei.",
        dd_miss_weapon = "Ausnahme",
        dd_miss_add = "Waffen-Ausnahme hinzufügen",
        opt_miss_add = "Waffe hinzufügen...",
        btn_miss_remove = "Ausnahme löschen",
        lbl_miss_list = "Ausnahmen",
        lbl_miss_none = "keine",
        opt_miss_none = "Keine Ausnahme",
        sl_weapon_miss = "Waffen-Fehlschusschance",
        p_miss_exc_t = "Fehlschusschance pro Waffe",
        p_miss_exc_c = "Wähle eine Waffe aus der Liste, um eine Ausnahme hinzuzufügen, wähle sie für ihre eigene Fehlschusschance oder lösche sie. Andere nutzen den globalen Wert.",
        sl_dist = "Max. Distanz",
        dd_target = "Zielmodus",
        opt_nearest = "Nächster Gegner",
        opt_crosshair = "Nächster zum Fadenkreuz",
        tog_visible = "Nur sichtbare Ziele",
        dd_part = "Körperteil",
        opt_body = "Körper", opt_head = "Kopf", opt_random = "Zufällig",
        lbl_target = "Ziel: —",
        btn_check = "Aktuelles Ziel prüfen",
        nf_t = "Ziel gefunden", nf_c = "%s | %d studs | %s",
        nn_t = "Kein Ziel", nn_c = "Kein passender Gegner in Reichweite und Sichtlinie.",
        sec_esp = "Spieler-ESP",
        p_esp_t = "ESP / Highlight",
        p_esp_c = "Nur clientseitig: Highlight + Name, Team, Distanz und Leben. Keine Remote-Events.",
        tog_esp = "Spieler-ESP", tog_names = "Namen und Distanz", tog_health = "Lebensbalken",
        tog_walls = "Durch Wände sichtbar", tog_allies = "Verbündete anzeigen", sl_espdist = "ESP-Distanz",
        sec_items = "Item-Aufnahme",
        p_items_t = "Stille Aufnahme",
        p_items_c = "Nimmt Kartenobjekte lautlos: teleportiert unter den Giver, nimmt das Objekt und kehrt zurück. Nur Team-Objekte und gekaufte Gamepässe.",
        dd_item = "Item zum Nehmen", btn_take = "Item nehmen",
        sec_auto = "Auto-Aufnahme",
        tog_auto_sel = "Ausgewähltes Item automatisch nehmen",
        tog_auto_weapons = "Waffen automatisch nehmen",
        tog_auto_key = "Schlüsselkarte automatisch nehmen",
        tog_auto_pistol = "Pistole (M9) automatisch nehmen",
        tog_auto_taser = "Taser & Handschellen automatisch nehmen",
        tog_auto_melee = "Nahkampf automatisch nehmen",
        tog_auto_keycard = "Schlüsselkarte automatisch aufheben",
        tog_auto_shield = "Schild automatisch nehmen",
        tog_auto_c4 = "C4 automatisch nehmen",
        tog_auto_food = "Essen automatisch aufheben",
        ni_missing_t = "Item nicht gefunden", ni_missing_c = "Dieses Item ist gerade nicht auf der Karte.",
        ni_requested_t = "Aufnahme gesendet", ni_requested_c = "Item gefunden: %s. Anfrage gesendet.",
        ni_got_t = "Item genommen", ni_got_c = "Aufgenommen: %s",
        ni_failed_t = "Aufnahme fehlgeschlagen", ni_failed_c = "Server gab das Item nicht (zu weit weg oder nicht erlaubt).",
        ni_have_t = "Item schon vorhanden", ni_have_c = "Du hast bereits: %s",
        it_mp5 = "MP5", it_remington = "Remington 870", it_ak = "AK-47", it_m4 = "M4A1",
        it_fal = "FAL", it_m700 = "M700", it_revolver = "Revolver", it_m9 = "M9 (Pistole)",
        it_shield = "Schild", it_keycard = "Schlüsselkarte", it_taser = "Taser",
        it_handcuffs = "Handschellen", it_knife = "Messer", it_hammer = "Hammer", it_c4 = "C4",
        it_food = "Kantinenessen", it_soda = "Limonade",
        p_save_t = "Einstellungen speichern",
        p_save_c = "Einstellungen werden in NexusHub/PrisonLife.rfld gespeichert und beim Neustart geladen.",
        p_lang_t = "Sprache", p_lang_c = "Kontosprache: %s (%s).",
        sec_safety = "Sicherheitsregeln",
        p_safe_t = "Was das Skript NICHT tut",
        p_safe_c = "Kein RequestTeamChange, ArrestPlayer, meleeEvent oder andere Honeypot-Remotes. Nur ShootEvent und Item-Remotes.",
        p_ban_t = "Ban-Risiko verringern",
        p_ban_c = "Halte die Fehlschusschance bei 20–40% und lass den Aimbot nicht dauerhaft an.",
        btn_panic = "Panik: Aimbot aus", np_t = "Aimbot aus", np_c = "ESP bleibt aktiv.",
        btn_reset = "Waffe zurücksetzen", nr_t = "Waffe zurückgesetzt", nr_c = "Schuss-Flag gelöscht. Waffe neu ausrüsten.",
        btn_close = "Alles aus und Menü schließen",
        st_off = "Ziel: — (Aimbot aus)", st_none = "Ziel: keins in Reichweite/Sicht",
        st_fmt = "Ziel: %s | %d studs | %s",
        n_loaded_t = "Nexus Hub",
        n_loaded_c1 = "Menü geladen. RightShift blendet es ein/aus. Aimbot an, 0% Fehlschuss.",
        n_loaded_c2 = "Menü geladen. RightShift blendet es ein/aus. Aimbot an, 0% Fehlschuss (Leuchtspuren nicht abgefangen).",
        n_unavail_t = "Aimbot nicht verfügbar",
        n_unavail_c1 = "ShootEvent in diesem Spiel nicht gefunden. ESP und Menü funktionieren.",
        n_unavail_c2 = "Executor unterstützt hookmetamethod/newcclosure nicht. ESP funktioniert.",
    },
    it = {
        tab_aim = "Aimbot", tab_esp = "ESP", tab_items = "Oggetti", tab_safety = "Sicurezza",
        sec_silent = "Silent Aim",
        p_how_t = "Come funziona",
        p_how_c = "I proiettili vanno al nemico eliminabile tramite ShootEvent. I traccianti visivi seguono il bersaglio. ForceField e detenuti innocenti vengono ignorati.",
        tog_aim = "Attiva aimbot",
        sl_miss = "Probabilità di mancare",
        p_miss_t = "Probabilità di mancare",
        p_miss_c = "0% — colpisce sempre. 100% — manca sempre: il proiettile va comunque verso il nemico e gli passa accanto.",
        dd_miss_weapon = "Eccezione",
        dd_miss_add = "Aggiungi arma eccezione",
        opt_miss_add = "Aggiungi arma...",
        btn_miss_remove = "Rimuovi eccezione",
        lbl_miss_list = "Eccezioni",
        lbl_miss_none = "nessuna",
        opt_miss_none = "Nessuna eccezione",
        sl_weapon_miss = "Errore dell'arma",
        p_miss_exc_t = "Errore per arma",
        p_miss_exc_c = "Scegli un'arma dalla lista per aggiungere un'eccezione, selezionala per il suo errore o eliminala. Le altre usano il valore globale.",
        sl_dist = "Distanza max",
        dd_target = "Modalità bersaglio",
        opt_nearest = "Nemico più vicino",
        opt_crosshair = "Più vicino al mirino",
        tog_visible = "Solo bersagli visibili",
        dd_part = "Parte del corpo",
        opt_body = "Corpo", opt_head = "Testa", opt_random = "Casuale",
        lbl_target = "Bersaglio: —",
        btn_check = "Controlla bersaglio attuale",
        nf_t = "Bersaglio trovato", nf_c = "%s | %d studs | %s",
        nn_t = "Nessun bersaglio", nn_c = "Nessun nemico adatto a portata e in linea di vista.",
        sec_esp = "ESP giocatori",
        p_esp_t = "ESP / Highlight",
        p_esp_c = "Solo client: Highlight + nome, squadra, distanza e salute. Nessun evento remoto.",
        tog_esp = "ESP giocatori", tog_names = "Nomi e distanza", tog_health = "Barra salute",
        tog_walls = "Visibile attraverso i muri", tog_allies = "Mostra alleati", sl_espdist = "Distanza ESP",
        sec_items = "Raccolta oggetti",
        p_items_t = "Raccolta silenziosa",
        p_items_c = "Prende oggetti dalla mappa in silenzio: si teletrasporta sotto il giver, prende l'oggetto e torna. Solo oggetti del tuo team e gamepass acquistati.",
        dd_item = "Oggetto da prendere", btn_take = "Prendi oggetto",
        sec_auto = "Raccolta automatica",
        tog_auto_sel = "Auto prendi oggetto selezionato",
        tog_auto_weapons = "Auto prendi armi",
        tog_auto_key = "Auto prendi key card",
        tog_auto_pistol = "Auto prendi pistola (M9)",
        tog_auto_taser = "Auto prendi Taser e manette",
        tog_auto_melee = "Auto prendi corpo a corpo",
        tog_auto_keycard = "Raccogli automaticamente la tessera",
        tog_auto_shield = "Auto prendi scudo",
        tog_auto_c4 = "Auto prendi C4",
        tog_auto_food = "Raccolta automatica cibo",
        ni_missing_t = "Oggetto non trovato", ni_missing_c = "Questo oggetto non è sulla mappa ora.",
        ni_requested_t = "Raccolta inviata", ni_requested_c = "Oggetto trovato: %s. Richiesta inviata.",
        ni_got_t = "Oggetto preso", ni_got_c = "Raccolto: %s",
        ni_failed_t = "Raccolta fallita", ni_failed_c = "Il server non ha dato l'oggetto (troppo lontano o non consentito).",
        ni_have_t = "Oggetto già posseduto", ni_have_c = "Hai già: %s",
        it_mp5 = "MP5", it_remington = "Remington 870", it_ak = "AK-47", it_m4 = "M4A1",
        it_fal = "FAL", it_m700 = "M700", it_revolver = "Revolver", it_m9 = "M9 (pistola)",
        it_shield = "Scudo", it_keycard = "Key card", it_taser = "Taser",
        it_handcuffs = "Manette", it_knife = "Coltello", it_hammer = "Martello", it_c4 = "C4",
        it_food = "Cibo della mensa", it_soda = "Bibita",
        p_save_t = "Salvataggio impostazioni",
        p_save_c = "Le impostazioni sono salvate in NexusHub/PrisonLife.rfld e ripristinate al riavvio.",
        p_lang_t = "Lingua", p_lang_c = "Lingua account: %s (%s).",
        sec_safety = "Regole di sicurezza",
        p_safe_t = "Cosa NON fa lo script",
        p_safe_c = "Nessun RequestTeamChange, ArrestPlayer, meleeEvent o altri remote honeypot. Solo ShootEvent e remote di raccolta.",
        p_ban_t = "Come ridurre il rischio ban",
        p_ban_c = "Tieni la probabilità di mancare al 20–40% e non lasciare l'aimbot sempre attivo.",
        btn_panic = "Panico: disattiva aimbot", np_t = "Aimbot disattivato", np_c = "L'ESP resta attivo.",
        btn_reset = "Resetta arma bloccata", nr_t = "Arma resettata", nr_c = "Flag di sparo pulito. Riesequipa l'arma.",
        btn_close = "Disattiva tutto e chiudi menu",
        st_off = "Bersaglio: — (aimbot disattivato)", st_none = "Bersaglio: nessuno a portata/vista",
        st_fmt = "Bersaglio: %s | %d studs | %s",
        n_loaded_t = "Nexus Hub",
        n_loaded_c1 = "Menu caricato. RightShift lo mostra/nasconde. Aimbot attivo, 0% di errore.",
        n_loaded_c2 = "Menu caricato. RightShift lo mostra/nasconde. Aimbot attivo, 0% di errore (traccianti non intercettati).",
        n_unavail_t = "Aimbot non disponibile",
        n_unavail_c1 = "ShootEvent non trovato in questo gioco. ESP e menu funzionano.",
        n_unavail_c2 = "L'executor non supporta hookmetamethod/newcclosure. L'ESP funziona.",
    },
    tr = {
        tab_aim = "Aimbot", tab_esp = "ESP", tab_items = "Eşyalar", tab_safety = "Güvenlik",
        sec_silent = "Silent Aim",
        p_how_t = "Nasıl çalışır",
        p_how_c = "Mermiler ShootEvent ile öldürülebilir düşmana gider. Görsel izler hedefi takip eder. ForceField ve masum mahkûmlar atlanır.",
        tog_aim = "Aimbot'u aç",
        sl_miss = "Kaçırma şansı",
        p_miss_t = "Kaçırma şansı",
        p_miss_c = "0% — her zaman isabet. 100% — her zaman ıskalar: mermi yine düşmana doğru gider ve yanından geçer.",
        dd_miss_weapon = "İstisna",
        dd_miss_add = "İstisna silah ekle",
        opt_miss_add = "Silah ekle...",
        btn_miss_remove = "İstisnayı sil",
        lbl_miss_list = "İstisnalar",
        lbl_miss_none = "yok",
        opt_miss_none = "İstisna yok",
        sl_weapon_miss = "Silah kaçırma şansı",
        p_miss_exc_t = "Silaha özel kaçırma şansı",
        p_miss_exc_c = "İstisna eklemek için listeden bir silah seç, kendi kaçırma oranı için seç veya sil. Diğerleri genel değeri kullanır.",
        sl_dist = "Maks. mesafe",
        dd_target = "Hedef modu",
        opt_nearest = "En yakın düşman",
        opt_crosshair = "Nişangaha en yakın",
        tog_visible = "Sadece görünen hedefler",
        dd_part = "Vücut bölgesi",
        opt_body = "Gövde", opt_head = "Kafa", opt_random = "Rastgele",
        lbl_target = "Hedef: —",
        btn_check = "Mevcut hedefi kontrol et",
        nf_t = "Hedef bulundu", nf_c = "%s | %d studs | %s",
        nn_t = "Hedef yok", nn_c = "Menzilde ve görüş hattında uygun düşman yok.",
        sec_esp = "Oyuncu ESP",
        p_esp_t = "ESP / Highlight",
        p_esp_c = "Sadece istemci: Highlight + isim, takım, mesafe ve can. Remote olay yok.",
        tog_esp = "Oyuncu ESP", tog_names = "İsim ve mesafe", tog_health = "Can çubuğu",
        tog_walls = "Duvarlardan görünür", tog_allies = "Dostları göster", sl_espdist = "ESP mesafesi",
        sec_items = "Eşya toplama",
        p_items_t = "Sessiz toplama",
        p_items_c = "Haritadaki eşyaları sessizce alır: giver'ın altına ışınlanır, eşyayı alır ve geri döner. Sadece takımının eşyaları ve satın alınan gamepass'ler.",
        dd_item = "Alınacak eşya", btn_take = "Eşyayı al",
        sec_auto = "Otomatik toplama",
        tog_auto_sel = "Seçili eşyayı otomatik al",
        tog_auto_weapons = "Silahları otomatik al",
        tog_auto_key = "Kartı otomatik al",
        tog_auto_pistol = "Tabancayı (M9) otomatik al",
        tog_auto_taser = "Taser ve kelepçeyi otomatik al",
        tog_auto_melee = "Yakın dövüşü otomatik al",
        tog_auto_keycard = "Otomatik kart toplama",
        tog_auto_shield = "Kalkanı otomatik al",
        tog_auto_c4 = "C4'ü otomatik al",
        tog_auto_food = "Yemekleri otomatik al",
        ni_missing_t = "Eşya bulunamadı", ni_missing_c = "Bu eşya şu anda haritada yok.",
        ni_requested_t = "Toplama gönderildi", ni_requested_c = "Eşya bulundu: %s. Toplama isteği gönderildi.",
        ni_got_t = "Eşya alındı", ni_got_c = "Alındı: %s",
        ni_failed_t = "Toplama başarısız", ni_failed_c = "Sunucu eşyayı vermedi (çok uzak veya izin yok).",
        ni_have_t = "Eşya zaten var", ni_have_c = "Zaten sende: %s",
        it_mp5 = "MP5", it_remington = "Remington 870", it_ak = "AK-47", it_m4 = "M4A1",
        it_fal = "FAL", it_m700 = "M700", it_revolver = "Revolver", it_m9 = "M9 (tabanca)",
        it_shield = "Kalkan", it_keycard = "Kart", it_taser = "Taser",
        it_handcuffs = "Kelepçe", it_knife = "Bıçak", it_hammer = "Çekiç", it_c4 = "C4",
        it_food = "Yemekhane yemeği", it_soda = "Gazoz",
        p_save_t = "Ayarları kaydetme",
        p_save_c = "Ayarlar NexusHub/PrisonLife.rfld dosyasına kaydedilir ve yeniden başlatınca yüklenir.",
        p_lang_t = "Dil", p_lang_c = "Hesap dili: %s (%s).",
        sec_safety = "Güvenlik kuralları",
        p_safe_t = "Script NELER yapmaz",
        p_safe_c = "RequestTeamChange, ArrestPlayer, meleeEvent veya honeypot remote yok. Sadece ShootEvent ve eşya toplama remote'ları.",
        p_ban_t = "Ban riskini azaltma",
        p_ban_c = "Kaçırma şansını 20–40% yap ve aimbot'u sürekli açık bırakma.",
        btn_panic = "Panik: aimbot'u kapat", np_t = "Aimbot kapatıldı", np_c = "ESP açık kalır.",
        btn_reset = "Takılan silahı sıfırla", nr_t = "Silah sıfırlandı", nr_c = "Ateş bayrağı temizlendi. Silahı yeniden kuşan.",
        btn_close = "Her şeyi kapat ve menüyü kapat",
        st_off = "Hedef: — (aimbot kapalı)", st_none = "Hedef: menzil/görüşte yok",
        st_fmt = "Hedef: %s | %d studs | %s",
        n_loaded_t = "Nexus Hub",
        n_loaded_c1 = "Menü yüklendi. RightShift gizler/gösterir. Aimbot açık, 0% ıska.",
        n_loaded_c2 = "Menü yüklendi. RightShift gizler/gösterir. Aimbot açık, 0% ıska (izler yakalanmadı).",
        n_unavail_t = "Aimbot kullanılamıyor",
        n_unavail_c1 = "ShootEvent bu oyunda bulunamadı. ESP ve menü çalışıyor.",
        n_unavail_c2 = "Executor hookmetamethod/newcclosure desteklemiyor. ESP çalışıyor.",
    },
    ar = {
        tab_aim = "الأيم بوت", tab_esp = "ESP", tab_items = "العناصر", tab_safety = "الأمان",
        sec_silent = "Silent Aim",
        p_how_t = "كيف يعمل",
        p_how_c = "الرصاص يتجه إلى العدو القابل للقتل عبر ShootEvent. الخطوط المرئية تتبع الهدف. يتم تجاهل ForceField والسجناء الأبرياء.",
        tog_aim = "تفعيل الأيم بوت",
        sl_miss = "نسبة الخطأ",
        p_miss_t = "نسبة الخطأ",
        p_miss_c = "0% — إصابة دائمة. 100% — خطأ دائم: الرصاصة تتجه نحو العدو وتمر بجانبه.",
        dd_miss_weapon = "استثناء",
        dd_miss_add = "إضافة سلاح استثناء",
        opt_miss_add = "إضافة سلاح...",
        btn_miss_remove = "حذف الاستثناء",
        lbl_miss_list = "الاستثناءات",
        lbl_miss_none = "لا يوجد",
        opt_miss_none = "بدون استثناء",
        sl_weapon_miss = "نسبة خطأ السلاح",
        p_miss_exc_t = "نسبة خطأ لكل سلاح",
        p_miss_exc_c = "اختر سلاحاً من القائمة لإضافة استثناء، ثم اختره لتحديد نسبة خطأ خاصة به أو احذفه. البقية تستخدم القيمة العامة.",
        sl_dist = "أقصى مسافة",
        dd_target = "وضع الهدف",
        opt_nearest = "أقرب عدو",
        opt_crosshair = "الأقرب للتصويب",
        tog_visible = "الأهداف المرئية فقط",
        dd_part = "جزء الجسم",
        opt_body = "الجسم", opt_head = "الرأس", opt_random = "عشوائي",
        lbl_target = "الهدف: —",
        btn_check = "فحص الهدف الحالي",
        nf_t = "تم العثور على هدف", nf_c = "%s | %d studs | %s",
        nn_t = "لا يوجد هدف", nn_c = "لا يوجد عدو مناسب في المدى وخط الرؤية.",
        sec_esp = "ESP اللاعبين",
        p_esp_t = "ESP / Highlight",
        p_esp_c = "من جهة العميل فقط: Highlight + الاسم والفريق والمسافة والصحة. بدون أحداث بعيدة.",
        tog_esp = "ESP اللاعبين", tog_names = "الأسماء والمسافة", tog_health = "شريط الصحة",
        tog_walls = "مرئي عبر الجدران", tog_allies = "إظهار الحلفاء", sl_espdist = "مسافة ESP",
        sec_items = "التقاط العناصر",
        p_items_t = "التقاط صامت",
        p_items_c = "يلتقط عناصر الخريطة بصمت: ينتقل تحت المعطي، يأخذ العنصر ثم يعود. فقط عناصر فريقك والـ gamepassات المشتراة.",
        dd_item = "العنصر المطلوب", btn_take = "خذ العنصر",
        sec_auto = "التقاط تلقائي",
        tog_auto_sel = "التقاط العنصر المحدد تلقائياً",
        tog_auto_weapons = "التقاط الأسلحة تلقائياً",
        tog_auto_key = "التقاط البطاقة تلقائياً",
        tog_auto_pistol = "التقاط المسدس (M9) تلقائياً",
        tog_auto_taser = "التقاط الصاعق والأصفاد تلقائياً",
        tog_auto_melee = "التقاط القتال القريب تلقائياً",
        tog_auto_keycard = "التقاط البطاقة تلقائياً",
        tog_auto_shield = "التقاط الدرع تلقائياً",
        tog_auto_c4 = "التقاط C4 تلقائياً",
        tog_auto_food = "التقاط الطعام تلقائياً",
        ni_missing_t = "العنصر غير موجود", ni_missing_c = "هذا العنصر غير موجود على الخريطة حالياً.",
        ni_requested_t = "تم إرسال الالتقاط", ni_requested_c = "تم العثور على العنصر: %s. تم إرسال الطلب.",
        ni_got_t = "تم أخذ العنصر", ni_got_c = "تم الالتقاط: %s",
        ni_failed_t = "فشل الالتقاط", ni_failed_c = "السيرفر لم يعطِ العنصر (بعيد جداً أو غير مسموح).",
        ni_have_t = "العنصر موجود لديك", ni_have_c = "لديك بالفعل: %s",
        it_mp5 = "MP5", it_remington = "Remington 870", it_ak = "AK-47", it_m4 = "M4A1",
        it_fal = "FAL", it_m700 = "M700", it_revolver = "مسدس دوار", it_m9 = "M9 (مسدس)",
        it_shield = "درع", it_keycard = "بطاقة", it_taser = "صاعق",
        it_handcuffs = "أصفاد", it_knife = "سكين", it_hammer = "مطرقة", it_c4 = "C4",
        it_food = "طعام المقصف", it_soda = "مشروب غازي",
        p_save_t = "حفظ الإعدادات",
        p_save_c = "تُحفظ الإعدادات في NexusHub/PrisonLife.rfld وتُستعاد بعد إعادة التشغيل.",
        p_lang_t = "اللغة", p_lang_c = "لغة الحساب: %s (%s).",
        sec_safety = "قواعد الأمان",
        p_safe_t = "ما لا يفعله السكربت",
        p_safe_c = "لا يستخدم RequestTeamChange أو ArrestPlayer أو meleeEvent أو أي remotes مصيدة. فقط ShootEvent والتقاط العناصر.",
        p_ban_t = "تقليل خطر الحظر",
        p_ban_c = "اجعل نسبة الخطأ 20–40% ولا تترك الأيم بوت يعمل دائماً.",
        btn_panic = "طوارئ: إيقاف الأيم بوت", np_t = "تم إيقاف الأيم بوت", np_c = "الـ ESP ما زال يعمل.",
        btn_reset = "إعادة ضبط السلاح", nr_t = "تم ضبط السلاح", nr_c = "تم مسح حالة التصويب. أعد تجهيز السلاح.",
        btn_close = "إيقاف الكل وإغلاق القائمة",
        st_off = "الهدف: — (الأيم بوت متوقف)", st_none = "الهدف: لا يوجد في المدى/الرؤية",
        st_fmt = "الهدف: %s | %d studs | %s",
        n_loaded_t = "Nexus Hub",
        n_loaded_c1 = "تم تحميل القائمة. RightShift يخفيها/يظهرها. الأيم بوت مفعل، نسبة الخطأ 0%.",
        n_loaded_c2 = "تم تحميل القائمة. RightShift يخفيها/يظهرها. الأيم بوت مفعل، نسبة الخطأ 0% (الخطوط غير ملتقطة).",
        n_unavail_t = "الأيم بوت غير متاح",
        n_unavail_c1 = "ShootEvent غير موجود في هذه اللعبة. ESP والقائمة يعملان.",
        n_unavail_c2 = "المشغل لا يدعم hookmetamethod/newcclosure. ESP يعمل.",
    },
    hi = {
        tab_aim = "ऐमबॉट", tab_esp = "ESP", tab_items = "आइटम", tab_safety = "सुरक्षा",
        sec_silent = "Silent Aim",
        p_how_t = "यह कैसे काम करता है",
        p_how_c = "गोलियां ShootEvent से मारने योग्य दुश्मन की ओर जाती हैं। विज़ुअल ट्रेसर लक्ष्य का पीछा करते हैं। ForceField और निर्दोष कैदी छोड़े जाते हैं।",
        tog_aim = "ऐमबॉट चालू करें",
        sl_miss = "मिस होने का मौका",
        p_miss_t = "मिस होने का मौका",
        p_miss_c = "0% — हमेशा हिट। 100% — हमेशा मिस: गोली फिर भी दुश्मन की ओर जाती है और उसके पास से निकल जाती है।",
        dd_miss_weapon = "अपवाद",
        dd_miss_add = "हथियार अपवाद जोड़ें",
        opt_miss_add = "हथियार जोड़ें...",
        btn_miss_remove = "अपवाद हटाएं",
        lbl_miss_list = "अपवाद",
        lbl_miss_none = "कोई नहीं",
        opt_miss_none = "कोई अपवाद नहीं",
        sl_weapon_miss = "हथियार मिस चांस",
        p_miss_exc_t = "हथियार के अनुसार मिस चांस",
        p_miss_exc_c = "सूची से हथियार चुनकर अपवाद जोड़ें, उसे चुनकर उसका मिस प्रतिशत सेट करें या हटाएं। बाकी वैश्विक मान का उपयोग करेंगे।",
        sl_dist = "अधिकतम दूरी",
        dd_target = "टारगेट मोड",
        opt_nearest = "निकटतम दुश्मन",
        opt_crosshair = "क्रॉसहेयर के सबसे करीब",
        tog_visible = "सिर्फ दिखने वाले टारगेट",
        dd_part = "शरीर का भाग",
        opt_body = "शरीर", opt_head = "सिर", opt_random = "रैंडम",
        lbl_target = "टारगेट: —",
        btn_check = "वर्तमान टारगेट जांचें",
        nf_t = "टारगेट मिला", nf_c = "%s | %d studs | %s",
        nn_t = "कोई टारगेट नहीं", nn_c = "रेंज और लाइन ऑफ साइट में कोई उपयुक्त दुश्मन नहीं।",
        sec_esp = "प्लेयर ESP",
        p_esp_t = "ESP / Highlight",
        p_esp_c = "सिर्फ क्लाइंट: Highlight + नाम, टीम, दूरी और हेल्थ। कोई remote इवेंट नहीं।",
        tog_esp = "प्लेयर ESP", tog_names = "नाम और दूरी", tog_health = "हेल्थ बार",
        tog_walls = "दीवारों के पार दिखे", tog_allies = "साथियों को दिखाएं", sl_espdist = "ESP दूरी",
        sec_items = "आइटम उठाना",
        p_items_t = "साइलेंट पिकअप",
        p_items_c = "मैप आइटम चुपचाप लेता है: giver के नीचे टेलीपोर्ट होकर आइटम लेता है और वापस आता है। केवल अपनी टीम के आइटम और खरीदे गए गेमपास।",
        dd_item = "उठाने वाला आइटम", btn_take = "आइटम लें",
        sec_auto = "ऑटो पिकअप",
        tog_auto_sel = "चुना हुआ आइटम ऑटो लें",
        tog_auto_weapons = "हथियार ऑटो लें",
        tog_auto_key = "की कार्ड ऑटो लें",
        tog_auto_pistol = "पिस्तौल (M9) ऑटो लें",
        tog_auto_taser = "टेसर और हथकड़ी ऑटो लें",
        tog_auto_melee = "मेली हथियार ऑटो लें",
        tog_auto_keycard = "की कार्ड ऑटो उठाएं",
        tog_auto_shield = "रायट शील्ड ऑटो लें",
        tog_auto_c4 = "C4 ऑटो लें",
        tog_auto_food = "भोजन ऑटो पिकअप",
        ni_missing_t = "आइटम नहीं मिला", ni_missing_c = "यह आइटम अभी मैप पर नहीं है।",
        ni_requested_t = "पिकअप भेजा गया", ni_requested_c = "आइटम मिला: %s। पिकअप रिक्वेस्ट भेजी गई।",
        ni_got_t = "आइटम मिल गया", ni_got_c = "उठाया: %s",
        ni_failed_t = "पिकअप फेल", ni_failed_c = "सर्वर ने आइटम नहीं दिया (बहुत दूर या अनुमति नहीं)।",
        ni_have_t = "आइटम पहले से है", ni_have_c = "आपके पास पहले से है: %s",
        it_mp5 = "MP5", it_remington = "Remington 870", it_ak = "AK-47", it_m4 = "M4A1",
        it_fal = "FAL", it_m700 = "M700", it_revolver = "रिवॉल्वर", it_m9 = "M9 (पिस्तौल)",
        it_shield = "शील्ड", it_keycard = "की कार्ड", it_taser = "टेसर",
        it_handcuffs = "हथकड़ी", it_knife = "चाकू", it_hammer = "हथौड़ा", it_c4 = "C4",
        it_food = "कैफ़ेटेरिया का खाना", it_soda = "सोडा",
        p_save_t = "सेटिंग्स सेव",
        p_save_c = "सेटिंग्स NexusHub/PrisonLife.rfld में सेव होती हैं और रीस्टार्ट पर वापस आती हैं।",
        p_lang_t = "भाषा", p_lang_c = "अकाउंट भाषा: %s (%s)।",
        sec_safety = "सुरक्षा नियम",
        p_safe_t = "स्क्रिप्ट क्या नहीं करती",
        p_safe_c = "RequestTeamChange, ArrestPlayer, meleeEvent या honeypot remote नहीं। सिर्फ ShootEvent और आइटम पिकअप remote।",
        p_ban_t = "बैन का खतरा कम करें",
        p_ban_c = "मिस चांस 20–40% रखें और ऐमबॉट हमेशा चालू न छोड़ें।",
        btn_panic = "पैनिक: ऐमबॉट बंद करें", np_t = "ऐमबॉट बंद", np_c = "ESP चालू रहेगा।",
        btn_reset = "फंसा हथियार रीसेट करें", nr_t = "हथियार रीसेट", nr_c = "शूटिंग फ्लैग साफ हुआ। हथियार दोबारा लें।",
        btn_close = "सब बंद करें और मेन्यू बंद करें",
        st_off = "टारगेट: — (ऐमबॉट बंद)", st_none = "टारगेट: रेंज/दिखाई में कोई नहीं",
        st_fmt = "टारगेट: %s | %d studs | %s",
        n_loaded_t = "Nexus Hub",
        n_loaded_c1 = "मेन्यू लोड हुआ। RightShift छिपाता/दिखाता है। ऐमबॉट चालू, 0% मिस।",
        n_loaded_c2 = "मेन्यू लोड हुआ। RightShift छिपाता/दिखाता है। ऐमबॉट चालू, 0% मिस (ट्रेसर नहीं पकड़े गए)।",
        n_unavail_t = "ऐमबॉट उपलब्ध नहीं",
        n_unavail_c1 = "इस गेम में ShootEvent नहीं मिला। ESP और मेन्यू काम करते हैं।",
        n_unavail_c2 = "Executor hookmetamethod/newcclosure सपोर्ट नहीं करता। ESP काम करता है।",
    },
    id = {
        tab_aim = "Aimbot", tab_esp = "ESP", tab_items = "Item", tab_safety = "Keamanan",
        sec_silent = "Silent Aim",
        p_how_t = "Cara kerja",
        p_how_c = "Peluru terbang ke musuh yang bisa dibunuh lewat ShootEvent. Tracer visual mengikuti target. ForceField dan tahanan tidak bersalah dilewati.",
        tog_aim = "Aktifkan aimbot",
        sl_miss = "Peluang meleset",
        p_miss_t = "Peluang meleset",
        p_miss_c = "0% — selalu kena. 100% — selalu meleset: peluru tetap menuju musuh dan lewat di sampingnya.",
        dd_miss_weapon = "Pengecualian",
        dd_miss_add = "Tambah senjata pengecualian",
        opt_miss_add = "Tambah senjata...",
        btn_miss_remove = "Hapus pengecualian",
        lbl_miss_list = "Pengecualian",
        lbl_miss_none = "tidak ada",
        opt_miss_none = "Tanpa pengecualian",
        sl_weapon_miss = "Peluang meleset senjata",
        p_miss_exc_t = "Peluang meleset per senjata",
        p_miss_exc_c = "Pilih senjata dari daftar untuk menambah pengecualian, pilih untuk peluang melesetnya sendiri, atau hapus. Senjata lain memakai nilai global.",
        sl_dist = "Jarak maks",
        dd_target = "Mode target",
        opt_nearest = "Musuh terdekat",
        opt_crosshair = "Terdekat ke crosshair",
        tog_visible = "Hanya target terlihat",
        dd_part = "Bagian tubuh",
        opt_body = "Badan", opt_head = "Kepala", opt_random = "Acak",
        lbl_target = "Target: —",
        btn_check = "Cek target saat ini",
        nf_t = "Target ditemukan", nf_c = "%s | %d studs | %s",
        nn_t = "Tidak ada target", nn_c = "Tidak ada musuh yang cocok dalam jangkauan dan garis pandang.",
        sec_esp = "ESP pemain",
        p_esp_t = "ESP / Highlight",
        p_esp_c = "Hanya klien: Highlight + nama, tim, jarak dan health. Tanpa remote event.",
        tog_esp = "ESP pemain", tog_names = "Nama dan jarak", tog_health = "Bar health",
        tog_walls = "Terlihat menembus dinding", tog_allies = "Tampilkan sekutu", sl_espdist = "Jarak ESP",
        sec_items = "Ambil item",
        p_items_t = "Ambil senyap",
        p_items_c = "Mengambil item peta dengan diam: teleport ke bawah giver, ambil item, lalu kembali. Hanya item timmu dan gamepass yang dibeli.",
        dd_item = "Item yang diambil", btn_take = "Ambil item",
        sec_auto = "Ambil otomatis",
        tog_auto_sel = "Ambil otomatis item terpilih",
        tog_auto_weapons = "Ambil otomatis senjata",
        tog_auto_key = "Ambil otomatis kartu",
        tog_auto_pistol = "Ambil otomatis pistol (M9)",
        tog_auto_taser = "Ambil otomatis Taser & borgol",
        tog_auto_melee = "Ambil otomatis senjata jarak dekat",
        tog_auto_keycard = "Ambil kartu otomatis",
        tog_auto_shield = "Ambil otomatis perisai",
        tog_auto_c4 = "Ambil otomatis C4",
        tog_auto_food = "Ambil makanan otomatis",
        ni_missing_t = "Item tidak ditemukan", ni_missing_c = "Item ini tidak ada di map sekarang.",
        ni_requested_t = "Permintaan dikirim", ni_requested_c = "Item ditemukan: %s. Permintaan ambil dikirim.",
        ni_got_t = "Item diambil", ni_got_c = "Diambil: %s",
        ni_failed_t = "Gagal mengambil", ni_failed_c = "Server tidak memberi item (terlalu jauh atau tidak diizinkan).",
        ni_have_t = "Item sudah ada", ni_have_c = "Kamu sudah punya: %s",
        it_mp5 = "MP5", it_remington = "Remington 870", it_ak = "AK-47", it_m4 = "M4A1",
        it_fal = "FAL", it_m700 = "M700", it_revolver = "Revolver", it_m9 = "M9 (pistol)",
        it_shield = "Perisai", it_keycard = "Kartu", it_taser = "Taser",
        it_handcuffs = "Borgol", it_knife = "Pisau", it_hammer = "Palu", it_c4 = "C4",
        it_food = "Makanan kantin", it_soda = "Soda",
        p_save_t = "Simpan pengaturan",
        p_save_c = "Pengaturan disimpan di NexusHub/PrisonLife.rfld dan dipulihkan setelah restart.",
        p_lang_t = "Bahasa", p_lang_c = "Bahasa akun: %s (%s).",
        sec_safety = "Aturan keamanan",
        p_safe_t = "Yang TIDAK dilakukan script",
        p_safe_c = "Tidak memakai RequestTeamChange, ArrestPlayer, meleeEvent atau honeypot remote. Hanya ShootEvent dan remote ambil item.",
        p_ban_t = "Mengurangi risiko ban",
        p_ban_c = "Jaga peluang meleset 20–40% dan jangan biarkan aimbot menyala terus.",
        btn_panic = "Panik: matikan aimbot", np_t = "Aimbot dimatikan", np_c = "ESP tetap aktif.",
        btn_reset = "Reset senjata macet", nr_t = "Senjata direset", nr_c = "Flag tembak dibersihkan. Pakai senjata lagi.",
        btn_close = "Matikan semua dan tutup menu",
        st_off = "Target: — (aimbot mati)", st_none = "Target: tidak ada dalam jangkauan/pandangan",
        st_fmt = "Target: %s | %d studs | %s",
        n_loaded_t = "Nexus Hub",
        n_loaded_c1 = "Menu dimuat. RightShift sembunyikan/tampilkan. Aimbot aktif, 0% meleset.",
        n_loaded_c2 = "Menu dimuat. RightShift sembunyikan/tampilkan. Aimbot aktif, 0% meleset (tracer tidak dicegat).",
        n_unavail_t = "Aimbot tidak tersedia",
        n_unavail_c1 = "ShootEvent tidak ditemukan di game ini. ESP dan menu tetap bekerja.",
        n_unavail_c2 = "Executor tidak mendukung hookmetamethod/newcclosure. ESP tetap bekerja.",
    },
    vi = {
        tab_aim = "Aimbot", tab_esp = "ESP", tab_items = "Vật phẩm", tab_safety = "An toàn",
        sec_silent = "Silent Aim",
        p_how_t = "Cách hoạt động",
        p_how_c = "Đạn bay tới kẻ địch có thể giết qua ShootEvent. Vệt đạn cũng bay tới mục tiêu. Bỏ qua ForceField và tù nhân vô tội.",
        tog_aim = "Bật aimbot",
        sl_miss = "Tỷ lệ trượt",
        p_miss_t = "Tỷ lệ trượt",
        p_miss_c = "0% — luôn trúng. 100% — luôn trượt: đạn vẫn bay về phía địch và lướt qua bên cạnh.",
        dd_miss_weapon = "Ngoại lệ",
        dd_miss_add = "Thêm vũ khí ngoại lệ",
        opt_miss_add = "Thêm vũ khí...",
        btn_miss_remove = "Xóa ngoại lệ",
        lbl_miss_list = "Ngoại lệ",
        lbl_miss_none = "không có",
        opt_miss_none = "Không có ngoại lệ",
        sl_weapon_miss = "Tỷ lệ trượt của vũ khí",
        p_miss_exc_t = "Tỷ lệ trượt riêng cho vũ khí",
        p_miss_exc_c = "Chọn vũ khí trong danh sách để thêm ngoại lệ, chọn để đặt tỷ lệ trượt riêng hoặc xóa. Các vũ khí khác dùng giá trị chung.",
        sl_dist = "Khoảng cách tối đa",
        dd_target = "Chế độ mục tiêu",
        opt_nearest = "Kẻ địch gần nhất",
        opt_crosshair = "Gần tâm ngắm nhất",
        tog_visible = "Chỉ mục tiêu nhìn thấy",
        dd_part = "Bộ phận cơ thể",
        opt_body = "Thân", opt_head = "Đầu", opt_random = "Ngẫu nhiên",
        lbl_target = "Mục tiêu: —",
        btn_check = "Kiểm tra mục tiêu hiện tại",
        nf_t = "Đã tìm thấy mục tiêu", nf_c = "%s | %d studs | %s",
        nn_t = "Không có mục tiêu", nn_c = "Không có kẻ địch phù hợp trong tầm và tầm nhìn.",
        sec_esp = "ESP người chơi",
        p_esp_t = "ESP / Highlight",
        p_esp_c = "Chỉ phía client: Highlight + tên, đội, khoảng cách và máu. Không gửi remote.",
        tog_esp = "ESP người chơi", tog_names = "Tên và khoảng cách", tog_health = "Thanh máu",
        tog_walls = "Nhìn xuyên tường", tog_allies = "Hiện đồng đội", sl_espdist = "Khoảng cách ESP",
        sec_items = "Nhặt vật phẩm",
        p_items_t = "Nhặt im lặng",
        p_items_c = "Lấy vật phẩm trên bản đồ một cách im lặng: dịch chuyển xuống dưới giver, lấy vật phẩm rồi quay lại. Chỉ vật phẩm của đội bạn và gamepass đã mua.",
        dd_item = "Vật phẩm cần lấy", btn_take = "Lấy vật phẩm",
        sec_auto = "Tự động nhặt",
        tog_auto_sel = "Tự nhặt vật phẩm đã chọn",
        tog_auto_weapons = "Tự nhặt vũ khí",
        tog_auto_key = "Tự nhặt thẻ từ",
        tog_auto_pistol = "Tự nhặt súng ngắn (M9)",
        tog_auto_taser = "Tự nhặt Taser & còng",
        tog_auto_melee = "Tự nhặt vũ khí cận chiến",
        tog_auto_keycard = "Tự động nhặt thẻ từ",
        tog_auto_shield = "Tự nhặt khiên",
        tog_auto_c4 = "Tự nhặt C4",
        tog_auto_food = "Tự động nhặt đồ ăn",
        ni_missing_t = "Không tìm thấy vật phẩm", ni_missing_c = "Vật phẩm này hiện không có trên bản đồ.",
        ni_requested_t = "Đã gửi yêu cầu", ni_requested_c = "Đã tìm thấy: %s. Đã gửi yêu cầu nhặt.",
        ni_got_t = "Đã lấy vật phẩm", ni_got_c = "Đã nhặt: %s",
        ni_failed_t = "Nhặt thất bại", ni_failed_c = "Server không đưa vật phẩm (quá xa hoặc không cho phép).",
        ni_have_t = "Đã có vật phẩm", ni_have_c = "Bạn đã có: %s",
        it_mp5 = "MP5", it_remington = "Remington 870", it_ak = "AK-47", it_m4 = "M4A1",
        it_fal = "FAL", it_m700 = "M700", it_revolver = "Súng lục ổ xoay", it_m9 = "M9 (súng ngắn)",
        it_shield = "Khiên", it_keycard = "Thẻ từ", it_taser = "Taser",
        it_handcuffs = "Còng tay", it_knife = "Dao", it_hammer = "Búa", it_c4 = "C4",
        it_food = "Đồ ăn căng tin", it_soda = "Nước ngọt",
        p_save_t = "Lưu cài đặt",
        p_save_c = "Cài đặt được lưu vào NexusHub/PrisonLife.rfld và khôi phục sau khi khởi động lại.",
        p_lang_t = "Ngôn ngữ", p_lang_c = "Ngôn ngữ tài khoản: %s (%s).",
        sec_safety = "Quy tắc an toàn",
        p_safe_t = "Script KHÔNG làm gì",
        p_safe_c = "Không gọi RequestTeamChange, ArrestPlayer, meleeEvent hay remote honeypot. Chỉ dùng ShootEvent và remote nhặt vật phẩm.",
        p_ban_t = "Giảm rủi ro bị ban",
        p_ban_c = "Để tỷ lệ trượt 20–40% và đừng bật aimbot liên tục.",
        btn_panic = "Hoảng loạn: tắt aimbot", np_t = "Đã tắt aimbot", np_c = "ESP vẫn bật.",
        btn_reset = "Reset súng bị kẹt", nr_t = "Đã reset súng", nr_c = "Đã xóa cờ bắn. Hãy trang bị lại súng.",
        btn_close = "Tắt tất cả và đóng menu",
        st_off = "Mục tiêu: — (aimbot tắt)", st_none = "Mục tiêu: không có trong tầm/nhìn",
        st_fmt = "Mục tiêu: %s | %d studs | %s",
        n_loaded_t = "Nexus Hub",
        n_loaded_c1 = "Đã tải menu. RightShift ẩn/hiện. Aimbot bật, 0% trượt.",
        n_loaded_c2 = "Đã tải menu. RightShift ẩn/hiện. Aimbot bật, 0% trượt (chưa chặn vệt đạn).",
        n_unavail_t = "Aimbot không khả dụng",
        n_unavail_c1 = "Không tìm thấy ShootEvent trong game này. ESP và menu vẫn hoạt động.",
        n_unavail_c2 = "Executor không hỗ trợ hookmetamethod/newcclosure. ESP vẫn hoạt động.",
    },
    th = {
        tab_aim = "Aimbot", tab_esp = "ESP", tab_items = "ไอเท็ม", tab_safety = "ความปลอดภัย",
        sec_silent = "Silent Aim",
        p_how_t = "วิธีการทำงาน",
        p_how_c = "กระสุนวิ่งไปยังศัตรูที่ฆ่าได้ผ่าน ShootEvent เส้นกระสุนก็ไปยังเป้าหมาย ข้าม ForceField และนักโทษบริสุทธิ์",
        tog_aim = "เปิด aimbot",
        sl_miss = "โอกาสพลาด",
        p_miss_t = "โอกาสพลาด",
        p_miss_c = "0% — ยิงโดนเสมอ 100% — พลาดเสมอ: กระสุนยังวิ่งไปทางศัตรูและผ่านข้างๆ",
        dd_miss_weapon = "ข้อยกเว้น",
        dd_miss_add = "เพิ่มอาวุธข้อยกเว้น",
        opt_miss_add = "เพิ่มอาวุธ...",
        btn_miss_remove = "ลบข้อยกเว้น",
        lbl_miss_list = "ข้อยกเว้น",
        lbl_miss_none = "ไม่มี",
        opt_miss_none = "ไม่มีข้อยกเว้น",
        sl_weapon_miss = "โอกาสพลาดของอาวุธ",
        p_miss_exc_t = "โอกาสพลาดแยกตามอาวุธ",
        p_miss_exc_c = "เลือกอาวุธจากรายการเพื่อเพิ่มข้อยกเว้น เลือกเพื่อตั้งโอกาสพลาดของมันเอง หรือลบ อาวุธอื่นใช้ค่าทั่วไป",
        sl_dist = "ระยะสูงสุด",
        dd_target = "โหมดเป้าหมาย",
        opt_nearest = "ศัตรูที่ใกล้ที่สุด",
        opt_crosshair = "ใกล้จุดเล็งที่สุด",
        tog_visible = "เฉพาะเป้าหมายที่มองเห็น",
        dd_part = "ส่วนของร่างกาย",
        opt_body = "ลำตัว", opt_head = "หัว", opt_random = "สุ่ม",
        lbl_target = "เป้าหมาย: —",
        btn_check = "ตรวจสอบเป้าหมายปัจจุบัน",
        nf_t = "พบเป้าหมาย", nf_c = "%s | %d studs | %s",
        nn_t = "ไม่มีเป้าหมาย", nn_c = "ไม่มีศัตรูที่เหมาะสมในระยะและแนวสายตา",
        sec_esp = "ESP ผู้เล่น",
        p_esp_t = "ESP / Highlight",
        p_esp_c = "ฝั่งไคลเอนต์เท่านั้น: Highlight + ชื่อ ทีม ระยะ และพลังชีวิต ไม่มี remote",
        tog_esp = "ESP ผู้เล่น", tog_names = "ชื่อและระยะ", tog_health = "แถบพลังชีวิต",
        tog_walls = "มองเห็นผ่านกำแพง", tog_allies = "แสดงพวกพ้อง", sl_espdist = "ระยะ ESP",
        sec_items = "เก็บไอเท็ม",
        p_items_t = "เก็บแบบเงียบ",
        p_items_c = "หยิบไอเทมบนแผนที่อย่างเงียบ ๆ: วาร์ปไปใต้ giver หยิบไอเทมแล้วกลับมา เฉพาะไอเทมของทีมคุณและ gamepass ที่ซื้อแล้ว",
        dd_item = "ไอเท็มที่จะเก็บ", btn_take = "เก็บไอเท็ม",
        sec_auto = "เก็บอัตโนมัติ",
        tog_auto_sel = "เก็บไอเท็มที่เลือกอัตโนมัติ",
        tog_auto_weapons = "เก็บอาวุธอัตโนมัติ",
        tog_auto_key = "เก็บคีย์การ์ดอัตโนมัติ",
        tog_auto_pistol = "เก็บปืนพก (M9) อัตโนมัติ",
        tog_auto_taser = "เก็บ Taser และกุญแจมืออัตโนมัติ",
        tog_auto_melee = "เก็บอาวุธระยะประชิดอัตโนมัติ",
        tog_auto_keycard = "เก็บการ์ดอัตโนมัติ",
        tog_auto_shield = "เก็บโล่อัตโนมัติ",
        tog_auto_c4 = "เก็บ C4 อัตโนมัติ",
        tog_auto_food = "หยิบอาหารอัตโนมัติ",
        ni_missing_t = "ไม่พบไอเท็ม", ni_missing_c = "ตอนนี้ไม่มีไอเท็มนี้บนแผนที่",
        ni_requested_t = "ส่งคำขอเก็บแล้ว", ni_requested_c = "พบไอเท็ม: %s ส่งคำขอเก็บแล้ว",
        ni_got_t = "ได้ไอเท็มแล้ว", ni_got_c = "เก็บได้: %s",
        ni_failed_t = "เก็บไม่สำเร็จ", ni_failed_c = "เซิร์ฟเวอร์ไม่ให้ไอเท็ม (ไกลเกินไปหรือไม่อนุญาต)",
        ni_have_t = "มีไอเท็มแล้ว", ni_have_c = "คุณมีแล้ว: %s",
        it_mp5 = "MP5", it_remington = "Remington 870", it_ak = "AK-47", it_m4 = "M4A1",
        it_fal = "FAL", it_m700 = "M700", it_revolver = "ปืนลูกโม่", it_m9 = "M9 (ปืนพก)",
        it_shield = "โล่", it_keycard = "คีย์การ์ด", it_taser = "Taser",
        it_handcuffs = "กุญแจมือ", it_knife = "มีด", it_hammer = "ค้อน", it_c4 = "C4",
        it_food = "อาหารโรงอาหาร", it_soda = "น้ำอัดลม",
        p_save_t = "บันทึกการตั้งค่า",
        p_save_c = "บันทึกการตั้งค่าไว้ที่ NexusHub/PrisonLife.rfld และคืนค่าเมื่อเริ่มใหม่",
        p_lang_t = "ภาษา", p_lang_c = "ภาษาบัญชี: %s (%s)",
        sec_safety = "กฎความปลอดภัย",
        p_safe_t = "สิ่งที่สคริปต์ไม่ทำ",
        p_safe_c = "ไม่เรียก RequestTeamChange, ArrestPlayer, meleeEvent หรือ honeypot remote ใช้แค่ ShootEvent และ remote เก็บไอเท็ม",
        p_ban_t = "ลดความเสี่ยงโดนแบน",
        p_ban_c = "ตั้งโอกาสพลาด 20–40% และอย่าเปิด aimbot ตลอดเวลา",
        btn_panic = "ฉุกเฉิน: ปิด aimbot", np_t = "ปิด aimbot แล้ว", np_c = "ESP ยังทำงาน",
        btn_reset = "รีเซ็ตปืนค้าง", nr_t = "รีเซ็ตปืนแล้ว", nr_c = "ล้างสถานะการยิงแล้ว ติดตั้งอาวุธใหม่",
        btn_close = "ปิดทั้งหมดและปิดเมนู",
        st_off = "เป้าหมาย: — (aimbot ปิด)", st_none = "เป้าหมาย: ไม่มีในระยะ/สายตา",
        st_fmt = "เป้าหมาย: %s | %d studs | %s",
        n_loaded_t = "Nexus Hub",
        n_loaded_c1 = "โหลดเมนูแล้ว RightShift ซ่อน/แสดง aimbot เปิด พลาด 0%",
        n_loaded_c2 = "โหลดเมนูแล้ว RightShift ซ่อน/แสดง aimbot เปิด พลาด 0% (ไม่ได้ดักเส้นกระสุน)",
        n_unavail_t = "aimbot ใช้ไม่ได้",
        n_unavail_c1 = "ไม่พบ ShootEvent ในเกมนี้ ESP และเมนูยังทำงาน",
        n_unavail_c2 = "Executor ไม่รองรับ hookmetamethod/newcclosure ESP ยังทำงาน",
    },
    ja = {
        tab_aim = "エイムボット", tab_esp = "ESP", tab_items = "アイテム", tab_safety = "安全",
        sec_silent = "Silent Aim",
        p_how_t = "仕組み",
        p_how_c = "通常の ShootEvent で倒せる敵に弾を飛ばします。視覚的な弾道も目標へ向かいます。ForceField と無実の囚人は除外されます。",
        tog_aim = "エイムボットを有効化",
        sl_miss = "外れる確率",
        p_miss_t = "外れる確率",
        p_miss_c = "0% — 必ず命中。100% — 必ず外れる：弾は敵の方向へ飛び、横を通過します。",
        dd_miss_weapon = "例外",
        dd_miss_add = "例外の武器を追加",
        opt_miss_add = "武器を追加...",
        btn_miss_remove = "例外を削除",
        lbl_miss_list = "例外",
        lbl_miss_none = "なし",
        opt_miss_none = "例外なし",
        sl_weapon_miss = "武器の外れ確率",
        p_miss_exc_t = "武器ごとの外れ確率",
        p_miss_exc_c = "リストから武器を選んで例外を追加し、選んで専用の外れ確率を設定するか削除します。他の武器は全体の値を使います。",
        sl_dist = "最大距離",
        dd_target = "ターゲットモード",
        opt_nearest = "最も近い敵",
        opt_crosshair = "照準に最も近い敵",
        tog_visible = "見える敵のみ",
        dd_part = "命中部位",
        opt_body = "胴体", opt_head = "頭", opt_random = "ランダム",
        lbl_target = "ターゲット: —",
        btn_check = "現在のターゲットを確認",
        nf_t = "ターゲット発見", nf_c = "%s | %d studs | %s",
        nn_t = "ターゲットなし", nn_c = "範囲内・視界内に適切な敵がいません。",
        sec_esp = "プレイヤー ESP",
        p_esp_t = "ESP / Highlight",
        p_esp_c = "クライアント側のみ：Highlight + 名前、チーム、距離、体力。Remote イベントなし。",
        tog_esp = "プレイヤー ESP", tog_names = "名前と距離", tog_health = "体力バー",
        tog_walls = "壁越しに見える", tog_allies = "味方も表示", sl_espdist = "ESP 距離",
        sec_items = "アイテム取得",
        p_items_t = "サイレント取得",
        p_items_c = "マップのアイテムを静かに取得します。ギバーの下へ移動してアイテムを取り、すぐ戻ります。自分のチームのアイテムと購入済みゲームパスのみ対象です。",
        dd_item = "取るアイテム", btn_take = "アイテムを取る",
        sec_auto = "自動取得",
        tog_auto_sel = "選択アイテムを自動取得",
        tog_auto_weapons = "武器を自動取得",
        tog_auto_key = "キーカードを自動取得",
        tog_auto_pistol = "ピストル (M9) を自動取得",
        tog_auto_taser = "テーザーと手錠を自動取得",
        tog_auto_melee = "近接武器を自動取得",
        tog_auto_keycard = "キーカードを自動取得",
        tog_auto_shield = "盾を自動取得",
        tog_auto_c4 = "C4 を自動取得",
        tog_auto_food = "食料を自動取得",
        ni_missing_t = "アイテムなし", ni_missing_c = "このアイテムは今マップにありません。",
        ni_requested_t = "取得リクエスト送信", ni_requested_c = "発見: %s。取得リクエストを送信しました。",
        ni_got_t = "アイテム取得", ni_got_c = "取得: %s",
        ni_failed_t = "取得失敗", ni_failed_c = "サーバーがアイテムを渡しませんでした（遠すぎるか不可）。",
        ni_have_t = "すでに所持", ni_have_c = "すでに所持: %s",
        it_mp5 = "MP5", it_remington = "Remington 870", it_ak = "AK-47", it_m4 = "M4A1",
        it_fal = "FAL", it_m700 = "M700", it_revolver = "リボルバー", it_m9 = "M9 (ピストル)",
        it_shield = "盾", it_keycard = "キーカード", it_taser = "テーザー",
        it_handcuffs = "手錠", it_knife = "ナイフ", it_hammer = "ハンマー", it_c4 = "C4",
        it_food = "食堂の食事", it_soda = "ソーダ",
        p_save_t = "設定の保存",
        p_save_c = "設定は NexusHub/PrisonLife.rfld に保存され、再起動後に復元されます。",
        p_lang_t = "言語", p_lang_c = "アカウント言語: %s (%s)。",
        sec_safety = "安全ルール",
        p_safe_t = "スクリプトがしないこと",
        p_safe_c = "RequestTeamChange、ArrestPlayer、meleeEvent などの honeypot remote は使いません。通常の ShootEvent とアイテム取得 remote のみ。",
        p_ban_t = "BAN リスクを下げる",
        p_ban_c = "外れる確率を 20–40% にし、エイムボットを常時オンにしないでください。",
        btn_panic = "パニック: エイムボット停止", np_t = "エイムボット停止", np_c = "ESP は有効のままです。",
        btn_reset = "武器の詰まりをリセット", nr_t = "武器をリセット", nr_c = "射撃フラグを解除しました。武器を再装備してください。",
        btn_close = "すべて停止してメニューを閉じる",
        st_off = "ターゲット: — (エイムボット停止)", st_none = "ターゲット: 範囲/視界内になし",
        st_fmt = "ターゲット: %s | %d studs | %s",
        n_loaded_t = "Nexus Hub",
        n_loaded_c1 = "メニュー読み込み完了。RightShift で表示切替。エイムボット有効、外れ 0%。",
        n_loaded_c2 = "メニュー読み込み完了。RightShift で表示切替。エイムボット有効、外れ 0%（弾道未捕捉）。",
        n_unavail_t = "エイムボット利用不可",
        n_unavail_c1 = "このゲームに ShootEvent がありません。ESP とメニューは動作します。",
        n_unavail_c2 = "Executor が hookmetamethod/newcclosure 非対応です。ESP は動作します。",
    },
    ko = {
        tab_aim = "에임봇", tab_esp = "ESP", tab_items = "아이템", tab_safety = "안전",
        sec_silent = "Silent Aim",
        p_how_t = "작동 방식",
        p_how_c = "일반 ShootEvent로 처치 가능한 적에게 총알을 보냅니다. 시각적 탄도도 목표로 향합니다. ForceField와 무고한 죄수는 제외됩니다.",
        tog_aim = "에임봇 켜기",
        sl_miss = "빗나갈 확률",
        p_miss_t = "빗나갈 확률",
        p_miss_c = "0% — 항상 명중. 100% — 항상 빗나감: 총알은 적 쪽으로 날아가 옆을 스칩니다.",
        dd_miss_weapon = "예외",
        dd_miss_add = "예외 무기 추가",
        opt_miss_add = "무기 추가...",
        btn_miss_remove = "예외 삭제",
        lbl_miss_list = "예외",
        lbl_miss_none = "없음",
        opt_miss_none = "예외 없음",
        sl_weapon_miss = "무기 빗나감 확률",
        p_miss_exc_t = "무기별 빗나감 확률",
        p_miss_exc_c = "목록에서 무기를 선택해 예외를 추가하고, 선택해 전용 빗나감 확률을 설정하거나 삭제하세요. 다른 무기는 전체 값을 사용합니다.",
        sl_dist = "최대 거리",
        dd_target = "목표 모드",
        opt_nearest = "가장 가까운 적",
        opt_crosshair = "조준점에 가장 가까운 적",
        tog_visible = "보이는 대상만",
        dd_part = "맞출 부위",
        opt_body = "몸통", opt_head = "머리", opt_random = "무작위",
        lbl_target = "목표: —",
        btn_check = "현재 목표 확인",
        nf_t = "목표 발견", nf_c = "%s | %d studs | %s",
        nn_t = "목표 없음", nn_c = "사거리와 시야 내에 적합한 적이 없습니다.",
        sec_esp = "플레이어 ESP",
        p_esp_t = "ESP / Highlight",
        p_esp_c = "클라이언트 전용: Highlight + 이름, 팀, 거리, 체력. Remote 이벤트 없음.",
        tog_esp = "플레이어 ESP", tog_names = "이름과 거리", tog_health = "체력 바",
        tog_walls = "벽 너머 보기", tog_allies = "아군 표시", sl_espdist = "ESP 거리",
        sec_items = "아이템 줍기",
        p_items_t = "조용한 줍기",
        p_items_c = "맵 아이템을 조용히 줍습니다. 기버 아래로 이동해 아이템을 가져온 뒤 돌아옵니다. 같은 팀 아이템과 구매한 게임패스만 대상입니다.",
        dd_item = "줍을 아이템", btn_take = "아이템 줍기",
        sec_auto = "자동 줍기",
        tog_auto_sel = "선택 아이템 자동 줍기",
        tog_auto_weapons = "무기 자동 줍기",
        tog_auto_key = "키카드 자동 줍기",
        tog_auto_pistol = "권총 (M9) 자동 줍기",
        tog_auto_taser = "테이저와 수갑 자동 줍기",
        tog_auto_melee = "근접 무기 자동 줍기",
        tog_auto_keycard = "키카드 자동 획득",
        tog_auto_shield = "방패 자동 줍기",
        tog_auto_c4 = "C4 자동 줍기",
        tog_auto_food = "음식 자동 줍기",
        ni_missing_t = "아이템 없음", ni_missing_c = "지금 맵에 이 아이템이 없습니다.",
        ni_requested_t = "줍기 요청 전송", ni_requested_c = "아이템 발견: %s. 줍기 요청을 보냈습니다.",
        ni_got_t = "아이템 획득", ni_got_c = "획득: %s",
        ni_failed_t = "줍기 실패", ni_failed_c = "서버가 아이템을 주지 않았습니다 (너무 멀거나 불가).",
        ni_have_t = "이미 보유", ni_have_c = "이미 보유 중: %s",
        it_mp5 = "MP5", it_remington = "Remington 870", it_ak = "AK-47", it_m4 = "M4A1",
        it_fal = "FAL", it_m700 = "M700", it_revolver = "리볼버", it_m9 = "M9 (권총)",
        it_shield = "방패", it_keycard = "키카드", it_taser = "테이저",
        it_handcuffs = "수갑", it_knife = "칼", it_hammer = "망치", it_c4 = "C4",
        it_food = "식당 음식", it_soda = "탄산음료",
        p_save_t = "설정 저장",
        p_save_c = "설정은 NexusHub/PrisonLife.rfld에 저장되며 재시작 후 복원됩니다.",
        p_lang_t = "언어", p_lang_c = "계정 언어: %s (%s).",
        sec_safety = "안전 규칙",
        p_safe_t = "스크립트가 하지 않는 것",
        p_safe_c = "RequestTeamChange, ArrestPlayer, meleeEvent 같은 honeypot remote를 쓰지 않습니다. ShootEvent와 아이템 줍기 remote만 사용.",
        p_ban_t = "밴 위험 줄이기",
        p_ban_c = "빗나갈 확률을 20–40%로 두고 에임봇을 항상 켜두지 마세요.",
        btn_panic = "패닉: 에임봇 끄기", np_t = "에임봇 꺼짐", np_c = "ESP는 유지됩니다.",
        btn_reset = "멈춘 총 리셋", nr_t = "총 리셋됨", nr_c = "발사 플래그를 초기화했습니다. 무기를 다시 장착하세요.",
        btn_close = "모두 끄고 메뉴 닫기",
        st_off = "목표: — (에임봇 꺼짐)", st_none = "목표: 사거리/시야에 없음",
        st_fmt = "목표: %s | %d studs | %s",
        n_loaded_t = "Nexus Hub",
        n_loaded_c1 = "메뉴 로드 완료. RightShift로 숨기기/보기. 에임봇 켜짐, 빗나감 0%.",
        n_loaded_c2 = "메뉴 로드 완료. RightShift로 숨기기/보기. 에임봇 켜짐, 빗나감 0% (탄도 미가로챔).",
        n_unavail_t = "에임봇 사용 불가",
        n_unavail_c1 = "이 게임에 ShootEvent가 없습니다. ESP와 메뉴는 작동합니다.",
        n_unavail_c2 = "Executor가 hookmetamethod/newcclosure를 지원하지 않습니다. ESP는 작동합니다.",
    },
    zh = {
        tab_aim = "自瞄", tab_esp = "透视", tab_items = "物品", tab_safety = "安全",
        sec_silent = "Silent Aim",
        p_how_t = "工作原理",
        p_how_c = "子弹通过正常 ShootEvent 飞向可击杀的敌人。视觉弹道也会跟随目标。跳过 ForceField 和无辜囚犯。",
        tog_aim = "启用自瞄",
        sl_miss = "未命中概率",
        p_miss_t = "未命中概率",
        p_miss_c = "0% — 必定命中。100% — 必定未命中：子弹仍飞向敌人并从其旁边掠过。",
        dd_miss_weapon = "例外",
        dd_miss_add = "添加例外武器",
        opt_miss_add = "添加武器...",
        btn_miss_remove = "删除例外",
        lbl_miss_list = "例外",
        lbl_miss_none = "无",
        opt_miss_none = "无例外",
        sl_weapon_miss = "武器未命中率",
        p_miss_exc_t = "按武器设置未命中率",
        p_miss_exc_c = "从列表选择武器以添加例外，选中后设置它自己的未命中率，或删除例外。其他武器使用全局值。",
        sl_dist = "最大距离",
        dd_target = "目标模式",
        opt_nearest = "最近的敌人",
        opt_crosshair = "最接近准星的敌人",
        tog_visible = "仅可见目标",
        dd_part = "命中部位",
        opt_body = "身体", opt_head = "头部", opt_random = "随机",
        lbl_target = "目标：—",
        btn_check = "检查当前目标",
        nf_t = "找到目标", nf_c = "%s | %d studs | %s",
        nn_t = "没有目标", nn_c = "范围内和视野内没有合适的敌人。",
        sec_esp = "玩家透视",
        p_esp_t = "ESP / Highlight",
        p_esp_c = "仅客户端：Highlight + 名字、队伍、距离和生命值。不发送远程事件。",
        tog_esp = "玩家透视", tog_names = "名字和距离", tog_health = "生命条",
        tog_walls = "穿墙可见", tog_allies = "显示队友", sl_espdist = "透视距离",
        sec_items = "拾取物品",
        p_items_t = "静默拾取",
        p_items_c = "静默拾取地图物品：传送到发放器下方，拾取后立即返回。仅限本队物品和已购买的游戏通行证。",
        dd_item = "要拾取的物品", btn_take = "拾取物品",
        sec_auto = "自动拾取",
        tog_auto_sel = "自动拾取所选物品",
        tog_auto_weapons = "自动拾取武器",
        tog_auto_key = "自动拾取门禁卡",
        tog_auto_pistol = "自动拾取手枪 (M9)",
        tog_auto_taser = "自动拾取电击枪和手铐",
        tog_auto_melee = "自动拾取近战武器",
        tog_auto_keycard = "自动拾取门禁卡",
        tog_auto_shield = "自动拾取防暴盾",
        tog_auto_c4 = "自动拾取 C4",
        tog_auto_food = "自动拾取食物",
        ni_missing_t = "未找到物品", ni_missing_c = "地图上现在没有这个物品。",
        ni_requested_t = "已发送拾取请求", ni_requested_c = "找到物品：%s。已发送拾取请求。",
        ni_got_t = "已拾取物品", ni_got_c = "已拾取：%s",
        ni_failed_t = "拾取失败", ni_failed_c = "服务器没有给予物品（太远或不允许）。",
        ni_have_t = "已拥有物品", ni_have_c = "你已经拥有：%s",
        it_mp5 = "MP5", it_remington = "Remington 870", it_ak = "AK-47", it_m4 = "M4A1",
        it_fal = "FAL", it_m700 = "M700", it_revolver = "左轮手枪", it_m9 = "M9（手枪）",
        it_shield = "防暴盾", it_keycard = "门禁卡", it_taser = "电击枪",
        it_handcuffs = "手铐", it_knife = "小刀", it_hammer = "锤子", it_c4 = "C4",
        it_food = "食堂食物", it_soda = "汽水",
        p_save_t = "保存设置",
        p_save_c = "设置保存在 NexusHub/PrisonLife.rfld，重启后自动恢复。",
        p_lang_t = "语言", p_lang_c = "账号语言：%s (%s)。",
        sec_safety = "安全规则",
        p_safe_t = "脚本不会做什么",
        p_safe_c = "不调用 RequestTeamChange、ArrestPlayer、meleeEvent 等蜜罐远程。只使用正常 ShootEvent 和物品拾取远程。",
        p_ban_t = "降低封号风险",
        p_ban_c = "保持 20–40% 未命中概率，不要一直开着自瞄。",
        btn_panic = "紧急：关闭自瞄", np_t = "自瞄已关闭", np_c = "透视保持开启。",
        btn_reset = "重置卡住的枪", nr_t = "枪械已重置", nr_c = "射击标志已清除。请重新装备武器。",
        btn_close = "关闭全部并关闭菜单",
        st_off = "目标：—（自瞄已关闭）", st_none = "目标：范围/视野内没有",
        st_fmt = "目标：%s | %d studs | %s",
        n_loaded_t = "Nexus Hub",
        n_loaded_c1 = "菜单已加载。RightShift 隐藏/显示。自瞄已开启，未命中 0%。",
        n_loaded_c2 = "菜单已加载。RightShift 隐藏/显示。自瞄已开启，未命中 0%（弹道未拦截）。",
        n_unavail_t = "自瞄不可用",
        n_unavail_c1 = "此游戏未找到 ShootEvent。透视和菜单仍可用。",
        n_unavail_c2 = "执行器不支持 hookmetamethod/newcclosure。透视仍可用。",
    },
    zh_tw = {
        tab_aim = "自瞄", tab_esp = "透視", tab_items = "物品", tab_safety = "安全",
        sec_silent = "Silent Aim",
        p_how_t = "運作方式",
        p_how_c = "子彈透過正常 ShootEvent 飛向可擊殺的敵人。視覺彈道也會跟隨目標。跳過 ForceField 和無辜囚犯。",
        tog_aim = "啟用自瞄",
        sl_miss = "未命中機率",
        p_miss_t = "未命中機率",
        p_miss_c = "0% — 必定命中。100% — 必定未命中：子彈仍飛向敵人並從旁邊掠過。",
        dd_miss_weapon = "例外",
        dd_miss_add = "新增例外武器",
        opt_miss_add = "新增武器...",
        btn_miss_remove = "刪除例外",
        lbl_miss_list = "例外",
        lbl_miss_none = "無",
        opt_miss_none = "無例外",
        sl_weapon_miss = "武器未命中率",
        p_miss_exc_t = "依武器設定未命中率",
        p_miss_exc_c = "從清單選擇武器以新增例外，選取後設定它自己的未命中率，或刪除例外。其他武器使用全域值。",
        sl_dist = "最大距離",
        dd_target = "目標模式",
        opt_nearest = "最近的敵人",
        opt_crosshair = "最接近準星的敵人",
        tog_visible = "僅可見目標",
        dd_part = "命中部位",
        opt_body = "身體", opt_head = "頭部", opt_random = "隨機",
        lbl_target = "目標：—",
        btn_check = "檢查目前目標",
        nf_t = "找到目標", nf_c = "%s | %d studs | %s",
        nn_t = "沒有目標", nn_c = "範圍內與視野內沒有合適的敵人。",
        sec_esp = "玩家透視",
        p_esp_t = "ESP / Highlight",
        p_esp_c = "僅用戶端：Highlight + 名字、隊伍、距離和生命值。不發送遠端事件。",
        tog_esp = "玩家透視", tog_names = "名字和距離", tog_health = "生命條",
        tog_walls = "穿牆可見", tog_allies = "顯示隊友", sl_espdist = "透視距離",
        sec_items = "拾取物品",
        p_items_t = "靜默拾取",
        p_items_c = "靜默拾取地圖物品：傳送到發放器下方，拾取後立即返回。僅限本隊物品和已購買的遊戲通行證。",
        dd_item = "要拾取的物品", btn_take = "拾取物品",
        sec_auto = "自動拾取",
        tog_auto_sel = "自動拾取所選物品",
        tog_auto_weapons = "自動拾取武器",
        tog_auto_key = "自動拾取門禁卡",
        tog_auto_pistol = "自動拾取手槍 (M9)",
        tog_auto_taser = "自動拾取電擊槍和手銬",
        tog_auto_melee = "自動拾取近戰武器",
        tog_auto_keycard = "自動拾取門禁卡",
        tog_auto_shield = "自動拾取防暴盾",
        tog_auto_c4 = "自動拾取 C4",
        tog_auto_food = "自動拾取食物",
        ni_missing_t = "未找到物品", ni_missing_c = "地圖上現在沒有這個物品。",
        ni_requested_t = "已發送拾取請求", ni_requested_c = "找到物品：%s。已發送拾取請求。",
        ni_got_t = "已拾取物品", ni_got_c = "已拾取：%s",
        ni_failed_t = "拾取失敗", ni_failed_c = "伺服器沒有給予物品（太遠或不允許）。",
        ni_have_t = "已擁有物品", ni_have_c = "你已經擁有：%s",
        it_mp5 = "MP5", it_remington = "Remington 870", it_ak = "AK-47", it_m4 = "M4A1",
        it_fal = "FAL", it_m700 = "M700", it_revolver = "左輪手槍", it_m9 = "M9（手槍）",
        it_shield = "防暴盾", it_keycard = "門禁卡", it_taser = "電擊槍",
        it_handcuffs = "手銬", it_knife = "小刀", it_hammer = "錘子", it_c4 = "C4",
        it_food = "食堂食物", it_soda = "汽水",
        p_save_t = "儲存設定",
        p_save_c = "設定儲存在 NexusHub/PrisonLife.rfld，重新啟動後自動還原。",
        p_lang_t = "語言", p_lang_c = "帳號語言：%s (%s)。",
        sec_safety = "安全規則",
        p_safe_t = "腳本不會做什麼",
        p_safe_c = "不呼叫 RequestTeamChange、ArrestPlayer、meleeEvent 等蜜罐遠端。只使用正常 ShootEvent 和物品拾取遠端。",
        p_ban_t = "降低封鎖風險",
        p_ban_c = "保持 20–40% 未命中機率，不要一直開著自瞄。",
        btn_panic = "緊急：關閉自瞄", np_t = "自瞄已關閉", np_c = "透視保持開啟。",
        btn_reset = "重設卡住的槍", nr_t = "槍械已重設", nr_c = "射擊旗標已清除。請重新裝備武器。",
        btn_close = "關閉全部並關閉選單",
        st_off = "目標：—（自瞄已關閉）", st_none = "目標：範圍/視野內沒有",
        st_fmt = "目標：%s | %d studs | %s",
        n_loaded_t = "Nexus Hub",
        n_loaded_c1 = "選單已載入。RightShift 隱藏/顯示。自瞄已開啟，未命中 0%。",
        n_loaded_c2 = "選單已載入。RightShift 隱藏/顯示。自瞄已開啟，未命中 0%（彈道未攔截）。",
        n_unavail_t = "自瞄不可用",
        n_unavail_c1 = "此遊戲未找到 ShootEvent。透視和選單仍可用。",
        n_unavail_c2 = "執行器不支援 hookmetamethod/newcclosure。透視仍可用。",
    },
    pl = {
        tab_aim = "Aimbot", tab_esp = "ESP", tab_items = "Przedmioty", tab_safety = "Bezpieczeństwo",
        sec_silent = "Silent Aim",
        p_how_t = "Jak to działa",
        p_how_c = "Pociski lecą do zabijalnego wroga przez ShootEvent. Smugi też lecą do celu. ForceField i niewinni więźniowie są pomijani.",
        tog_aim = "Włącz aimbot",
        sl_miss = "Szansa pudła",
        p_miss_t = "Szansa pudła",
        p_miss_c = "0% — zawsze trafia. 100% — zawsze pudłuje: pocisk leci w stronę wroga i przelatuje obok.",
        dd_miss_weapon = "Wyjątek",
        dd_miss_add = "Dodaj broń wyjątkową",
        opt_miss_add = "Dodaj broń...",
        btn_miss_remove = "Usuń wyjątek",
        lbl_miss_list = "Wyjątki",
        lbl_miss_none = "brak",
        opt_miss_none = "Brak wyjątku",
        sl_weapon_miss = "Szansa pudła broni",
        p_miss_exc_t = "Szansa pudła dla broni",
        p_miss_exc_c = "Wybierz broń z listy, aby dodać wyjątek, wybierz ją, aby ustawić własną szansę pudła, lub usuń. Pozostałe używają wartości globalnej.",
        sl_dist = "Maks. dystans",
        dd_target = "Tryb celu",
        opt_nearest = "Najbliższy wróg",
        opt_crosshair = "Najbliżej celownika",
        tog_visible = "Tylko widoczne cele",
        dd_part = "Część ciała",
        opt_body = "Ciało", opt_head = "Głowa", opt_random = "Losowo",
        lbl_target = "Cel: —",
        btn_check = "Sprawdź aktualny cel",
        nf_t = "Znaleziono cel", nf_c = "%s | %d studs | %s",
        nn_t = "Brak celu", nn_c = "Brak odpowiedniego wroga w zasięgu i linii wzroku.",
        sec_esp = "ESP graczy",
        p_esp_t = "ESP / Highlight",
        p_esp_c = "Tylko klient: Highlight + nazwa, drużyna, dystans i zdrowie. Bez zdarzeń remote.",
        tog_esp = "ESP graczy", tog_names = "Nazwy i dystans", tog_health = "Pasek zdrowia",
        tog_walls = "Widoczne przez ściany", tog_allies = "Pokaż sojuszników", sl_espdist = "Dystans ESP",
        sec_items = "Podnoszenie przedmiotów",
        p_items_t = "Ciche podnoszenie",
        p_items_c = "Po cichu zbiera przedmioty z mapy: teleportuje się pod giver, zabiera przedmiot i wraca. Tylko przedmioty twojej drużyny i kupione gamepassy.",
        dd_item = "Przedmiot do wzięcia", btn_take = "Weź przedmiot",
        sec_auto = "Auto podnoszenie",
        tog_auto_sel = "Auto bierz wybrany przedmiot",
        tog_auto_weapons = "Auto bierz bronie",
        tog_auto_key = "Auto bierz kartę",
        tog_auto_pistol = "Auto bierz pistolet (M9)",
        tog_auto_taser = "Auto bierz Taser i kajdanki",
        tog_auto_melee = "Auto bierz broń białą",
        tog_auto_keycard = "Automatyczne podnoszenie karty",
        tog_auto_shield = "Auto bierz tarczę",
        tog_auto_c4 = "Auto bierz C4",
        tog_auto_food = "Automatyczne zbieranie jedzenia",
        ni_missing_t = "Nie znaleziono przedmiotu", ni_missing_c = "Tego przedmiotu nie ma teraz na mapie.",
        ni_requested_t = "Wysłano podniesienie", ni_requested_c = "Znaleziono: %s. Wysłano prośbę o podniesienie.",
        ni_got_t = "Wzięto przedmiot", ni_got_c = "Podniesiono: %s",
        ni_failed_t = "Nie udało się podnieść", ni_failed_c = "Serwer nie dał przedmiotu (za daleko lub brak zgody).",
        ni_have_t = "Przedmiot już jest", ni_have_c = "Masz już: %s",
        it_mp5 = "MP5", it_remington = "Remington 870", it_ak = "AK-47", it_m4 = "M4A1",
        it_fal = "FAL", it_m700 = "M700", it_revolver = "Rewolwer", it_m9 = "M9 (pistolet)",
        it_shield = "Tarcza", it_keycard = "Karta", it_taser = "Taser",
        it_handcuffs = "Kajdanki", it_knife = "Nóż", it_hammer = "Młotek", it_c4 = "C4",
        it_food = "Jedzenie ze stołówki", it_soda = "Napój gazowany",
        p_save_t = "Zapisywanie ustawień",
        p_save_c = "Ustawienia są zapisywane w NexusHub/PrisonLife.rfld i przywracane po restarcie.",
        p_lang_t = "Język", p_lang_c = "Język konta: %s (%s).",
        sec_safety = "Zasady bezpieczeństwa",
        p_safe_t = "Czego skrypt NIE robi",
        p_safe_c = "Brak RequestTeamChange, ArrestPlayer, meleeEvent i innych honeypot remote. Tylko ShootEvent i remote podnoszenia.",
        p_ban_t = "Jak zmniejszyć ryzyko bana",
        p_ban_c = "Utrzymuj 20–40% szansy pudła i nie zostawiaj aimbota włączonego na stałe.",
        btn_panic = "Panika: wyłącz aimbot", np_t = "Aimbot wyłączony", np_c = "ESP nadal działa.",
        btn_reset = "Reset zawieszonej broni", nr_t = "Broń zresetowana", nr_c = "Flaga strzału wyczyszczona. Załóż broń ponownie.",
        btn_close = "Wyłącz wszystko i zamknij menu",
        st_off = "Cel: — (aimbot wyłączony)", st_none = "Cel: brak w zasięgu/widoku",
        st_fmt = "Cel: %s | %d studs | %s",
        n_loaded_t = "Nexus Hub",
        n_loaded_c1 = "Menu załadowane. RightShift ukrywa/pokazuje. Aimbot włączony, 0% pudła.",
        n_loaded_c2 = "Menu załadowane. RightShift ukrywa/pokazuje. Aimbot włączony, 0% pudła (smugi nieprzechwycone).",
        n_unavail_t = "Aimbot niedostępny",
        n_unavail_c1 = "Nie znaleziono ShootEvent w tej grze. ESP i menu działają.",
        n_unavail_c2 = "Executor nie wspiera hookmetamethod/newcclosure. ESP działa.",
    },
    uk = {
        tab_aim = "Аімбот", tab_esp = "Підсвітка", tab_items = "Предмети", tab_safety = "Безпека",
        sec_silent = "Silent Aim",
        p_how_t = "Як це працює",
        p_how_c = "Кулі летять у вбиваного ворога через штатний ShootEvent. Візуальні трасери теж ідуть у ціль. ForceField і невинні в'язні пропускаються.",
        tog_aim = "Увімкнути аімбот",
        sl_miss = "Шанс промаху",
        p_miss_t = "Шанс промаху",
        p_miss_c = "0% — завжди в ціль. 100% — завжди мимо: куля все одно летить у бік ворога й проходить поруч.",
        dd_miss_weapon = "Виняток",
        dd_miss_add = "Додати зброю-виняток",
        opt_miss_add = "Додати зброю...",
        btn_miss_remove = "Видалити виняток",
        lbl_miss_list = "Винятки",
        lbl_miss_none = "немає",
        opt_miss_none = "Без винятку",
        sl_weapon_miss = "Особистий шанс промаху",
        p_miss_exc_t = "Особистий шанс для зброї",
        p_miss_exc_c = "Вибери зброю зі списку, щоб додати виняток, вибери її для особистого шансу промаху або видали. Інші використовують загальне значення.",
        sl_dist = "Макс. дистанція",
        dd_target = "Режим цілі",
        opt_nearest = "Найближчий ворог",
        opt_crosshair = "Найближчий до прицілу",
        tog_visible = "Лише видимі цілі",
        dd_part = "Частина тіла",
        opt_body = "Торс", opt_head = "Голова", opt_random = "Випадково",
        lbl_target = "Ціль: —",
        btn_check = "Перевірити поточну ціль",
        nf_t = "Ціль знайдено", nf_c = "%s | %d studs | %s",
        nn_t = "Цілі немає", nn_c = "Немає підходящого ворога в радіусі та зоні видимості.",
        sec_esp = "Підсвітка гравців",
        p_esp_t = "ESP / Highlight",
        p_esp_c = "Лише клієнт: Highlight + ім'я, команда, дистанція та здоров'я. Без remote-подій.",
        tog_esp = "Підсвітка гравців", tog_names = "Імена та дистанція", tog_health = "Смужка здоров'я",
        tog_walls = "Видно крізь стіни", tog_allies = "Показувати союзників", sl_espdist = "Дистанція підсвітки",
        sec_items = "Підбір предметів",
        p_items_t = "Тихий підбір",
        p_items_c = "Тихо підбирає предмети з карти: телепортується під гівер, забирає предмет і повертається. Лише предмети своєї команди та куплені геймпаси.",
        dd_item = "Предмет для підбору", btn_take = "Взяти предмет",
        sec_auto = "Автопідбір",
        tog_auto_sel = "Автопідбір вибраного предмета",
        tog_auto_weapons = "Автопідбір зброї",
        tog_auto_key = "Автопідбір ключ-карти",
        tog_auto_pistol = "Автопідбір пістолета (M9)",
        tog_auto_taser = "Автопідбір тазера й наручників",
        tog_auto_melee = "Автопідбір ближнього бою",
        tog_auto_keycard = "Автопідбір ключ-карти",
        tog_auto_shield = "Автопідбір щита",
        tog_auto_c4 = "Автопідбір C4",
        tog_auto_food = "Автопідбір їжі",
        ni_missing_t = "Предмет не знайдено", ni_missing_c = "Зараз цього предмета немає на карті.",
        ni_requested_t = "Запит надіслано", ni_requested_c = "Предмет знайдено: %s. Запит на підбір надіслано.",
        ni_got_t = "Предмет взято", ni_got_c = "Підібрано: %s",
        ni_failed_t = "Не вдалося підібрати", ni_failed_c = "Сервер не видав предмет (далеко або не можна).",
        ni_have_t = "Предмет уже є", ni_have_c = "У тебе вже є: %s",
        it_mp5 = "MP5", it_remington = "Remington 870", it_ak = "AK-47", it_m4 = "M4A1",
        it_fal = "FAL", it_m700 = "M700", it_revolver = "Револьвер", it_m9 = "M9 (пістолет)",
        it_shield = "Щит", it_keycard = "Ключ-карта", it_taser = "Тазер",
        it_handcuffs = "Наручники", it_knife = "Ніж", it_hammer = "Молоток", it_c4 = "C4",
        it_food = "Їжа з їдальні", it_soda = "Газованка",
        p_save_t = "Збереження налаштувань",
        p_save_c = "Налаштування зберігаються в NexusHub/PrisonLife.rfld і відновлюються після перезапуску.",
        p_lang_t = "Мова", p_lang_c = "Мова акаунта: %s (%s).",
        sec_safety = "Правила безпеки",
        p_safe_t = "Що скрипт НЕ робить",
        p_safe_c = "Жодних RequestTeamChange, ArrestPlayer, meleeEvent та інших honeypot-remote. Лише ShootEvent і remote підбору предметів.",
        p_ban_t = "Як знизити ризик бану",
        p_ban_c = "Тримай шанс промаху 20–40% і не залишай аімбот увімкненим постійно.",
        btn_panic = "Паніка: вимкнути аімбот", np_t = "Аімбот вимкнено", np_c = "Підсвітка залишилася.",
        btn_reset = "Скинути застряглу зброю", nr_t = "Зброю скинуто", nr_c = "Прапорець стрільби скинуто. Переекіпіруй зброю.",
        btn_close = "Вимкнути все й закрити меню",
        st_off = "Ціль: — (аімбот вимкнено)", st_none = "Ціль: немає в радіусі/видимості",
        st_fmt = "Ціль: %s | %d studs | %s",
        n_loaded_t = "Nexus Hub",
        n_loaded_c1 = "Меню завантажено. RightShift ховає/показує. Аімбот увімкнено, промах 0%.",
        n_loaded_c2 = "Меню завантажено. RightShift ховає/показує. Аімбот увімкнено, промах 0% (трасери не перехоплено).",
        n_unavail_t = "Аімбот недоступний",
        n_unavail_c1 = "ShootEvent не знайдено в цій грі. ESP і меню працюють.",
        n_unavail_c2 = "Executor не підтримує hookmetamethod/newcclosure. ESP працює.",
    },
    nl = {
        tab_aim = "Aimbot", tab_esp = "ESP", tab_items = "Items", tab_safety = "Veiligheid",
        sec_silent = "Silent Aim",
        p_how_t = "Hoe het werkt",
        p_how_c = "Kogels vliegen via ShootEvent naar een doodbare vijand. Visuele sporen volgen het doel. ForceField en onschuldige gevangenen worden overgeslagen.",
        tog_aim = "Aimbot inschakelen",
        sl_miss = "Miskans",
        p_miss_t = "Miskans",
        p_miss_c = "0% — raakt altijd. 100% — mist altijd: de kogel vliegt nog steeds naar de vijand en gaat er langs.",
        dd_miss_weapon = "Uitzondering",
        dd_miss_add = "Wapen-uitzondering toevoegen",
        opt_miss_add = "Wapen toevoegen...",
        btn_miss_remove = "Uitzondering verwijderen",
        lbl_miss_list = "Uitzonderingen",
        lbl_miss_none = "geen",
        opt_miss_none = "Geen uitzondering",
        sl_weapon_miss = "Wapen-mis kans",
        p_miss_exc_t = "Mis kans per wapen",
        p_miss_exc_c = "Kies een wapen uit de lijst om een uitzondering toe te voegen, selecteer het voor de eigen miskans of verwijder het. Andere wapens gebruiken de algemene waarde.",
        sl_dist = "Max. afstand",
        dd_target = "Doelmodus",
        opt_nearest = "Dichtstbijzijnde vijand",
        opt_crosshair = "Dichtst bij kruis",
        tog_visible = "Alleen zichtbare doelen",
        dd_part = "Lichaamsdeel",
        opt_body = "Lichaam", opt_head = "Hoofd", opt_random = "Willekeurig",
        lbl_target = "Doel: —",
        btn_check = "Huidig doel controleren",
        nf_t = "Doel gevonden", nf_c = "%s | %d studs | %s",
        nn_t = "Geen doel", nn_c = "Geen geschikte vijand binnen bereik en zichtlijn.",
        sec_esp = "Speler-ESP",
        p_esp_t = "ESP / Highlight",
        p_esp_c = "Alleen client: Highlight + naam, team, afstand en health. Geen remote-events.",
        tog_esp = "Speler-ESP", tog_names = "Namen en afstand", tog_health = "Healthbalk",
        tog_walls = "Zichtbaar door muren", tog_allies = "Bondgenoten tonen", sl_espdist = "ESP-afstand",
        sec_items = "Items oppakken",
        p_items_t = "Stil oppakken",
        p_items_c = "Pakt kaartitems stil op: teleporteert onder de giver, pakt het item en keert terug. Alleen items van je team en gekochte gamepasses.",
        dd_item = "Item om te pakken", btn_take = "Item pakken",
        sec_auto = "Auto oppakken",
        tog_auto_sel = "Geselecteerd item automatisch pakken",
        tog_auto_weapons = "Wapens automatisch pakken",
        tog_auto_key = "Keycard automatisch pakken",
        tog_auto_pistol = "Pistool (M9) automatisch pakken",
        tog_auto_taser = "Taser en handboeien automatisch pakken",
        tog_auto_melee = "Melee automatisch pakken",
        tog_auto_keycard = "Keycard automatisch oppakken",
        tog_auto_shield = "Schild automatisch pakken",
        tog_auto_c4 = "C4 automatisch pakken",
        tog_auto_food = "Eten automatisch oppakken",
        ni_missing_t = "Item niet gevonden", ni_missing_c = "Dit item is nu niet op de kaart.",
        ni_requested_t = "Oppakken verzonden", ni_requested_c = "Item gevonden: %s. Verzoek verzonden.",
        ni_got_t = "Item gepakt", ni_got_c = "Opgepakt: %s",
        ni_failed_t = "Oppakken mislukt", ni_failed_c = "Server gaf het item niet (te ver of niet toegestaan).",
        ni_have_t = "Item al in bezit", ni_have_c = "Je hebt al: %s",
        it_mp5 = "MP5", it_remington = "Remington 870", it_ak = "AK-47", it_m4 = "M4A1",
        it_fal = "FAL", it_m700 = "M700", it_revolver = "Revolver", it_m9 = "M9 (pistool)",
        it_shield = "Schild", it_keycard = "Keycard", it_taser = "Taser",
        it_handcuffs = "Handboeien", it_knife = "Mes", it_hammer = "Hamer", it_c4 = "C4",
        it_food = "Kantine-eten", it_soda = "Frisdrank",
        p_save_t = "Instellingen opslaan",
        p_save_c = "Instellingen worden opgeslagen in NexusHub/PrisonLife.rfld en hersteld na herstart.",
        p_lang_t = "Taal", p_lang_c = "Accounttaal: %s (%s).",
        sec_safety = "Veiligheidsregels",
        p_safe_t = "Wat het script NIET doet",
        p_safe_c = "Geen RequestTeamChange, ArrestPlayer, meleeEvent of andere honeypot-remotes. Alleen ShootEvent en item-remotes.",
        p_ban_t = "Banrisico verlagen",
        p_ban_c = "Houd miskans op 20–40% en laat aimbot niet altijd aan staan.",
        btn_panic = "Paniek: aimbot uit", np_t = "Aimbot uit", np_c = "ESP blijft aan.",
        btn_reset = "Vastgelopen wapen resetten", nr_t = "Wapen gereset", nr_c = "Schietvlag gewist. Heruitrust je wapen.",
        btn_close = "Alles uit en menu sluiten",
        st_off = "Doel: — (aimbot uit)", st_none = "Doel: geen binnen bereik/zicht",
        st_fmt = "Doel: %s | %d studs | %s",
        n_loaded_t = "Nexus Hub",
        n_loaded_c1 = "Menu geladen. RightShift verbergt/toont. Aimbot aan, 0% mis.",
        n_loaded_c2 = "Menu geladen. RightShift verbergt/toont. Aimbot aan, 0% mis (sporen niet onderschept).",
        n_unavail_t = "Aimbot niet beschikbaar",
        n_unavail_c1 = "ShootEvent niet gevonden in dit spel. ESP en menu werken.",
        n_unavail_c2 = "Executor ondersteunt hookmetamethod/newcclosure niet. ESP werkt.",
    },
}

local LANG_NAMES = {
    en = "English", ru = "Русский", es = "Español", pt = "Português", fr = "Français",
    de = "Deutsch", it = "Italiano", tr = "Türkçe", ar = "العربية", hi = "हिन्दी",
    id = "Bahasa Indonesia", vi = "Tiếng Việt", th = "ไทย", ja = "日本語", ko = "한국어",
    zh = "中文（简体）", zh_tw = "中文（繁體）", pl = "Polski", uk = "Українська", nl = "Nederlands",
}

local CURRENT_LANG = "en"
local CURRENT_LOCALE = "en-us"

local function detectLanguage()
    local locale = ""
    local ok, id = pcall(function()
        return LocalPlayer.LocaleId
    end)
    if ok and type(id) == "string" and #id > 0 then
        locale = id
    else
        local ok2, id2 = pcall(function()
            return game:GetService("LocalizationService").RobloxLocaleId
        end)
        if ok2 and type(id2) == "string" then
            locale = id2
        end
    end
    locale = string.lower(locale)
    CURRENT_LOCALE = locale
    local code = string.match(locale, "^(%a+)") or "en"
    if code == "zh" then
        if string.find(locale, "tw", 1, true) or string.find(locale, "hk", 1, true) or string.find(locale, "hant", 1, true) then
            return "zh_tw"
        end
        return "zh"
    end
    if code == "pt" then
        return "pt"
    end
    if Locales[code] then
        return code
    end
    return "en"
end

local function L(key, ...)
    local pack = Locales[CURRENT_LANG]
    local text = (pack and pack[key]) or Locales.en[key] or key
    if select("#", ...) > 0 then
        local ok, formatted = pcall(string.format, text, ...)
        if ok then
            return formatted
        end
    end
    return text
end

CURRENT_LANG = detectLanguage()


local G = (type(getgenv) == "function" and getgenv()) or _G

if G.__PLSafeCleanup then
    pcall(G.__PLSafeCleanup)
end

-- Disable the old hook (first version): let it pass through, and install
-- the new hook on top as a separate global.
if G.__PLSafeAimHook and G.__PLSafeAimHook.State then
    G.__PLSafeAimHook.State.Aimbot = false
end

local function resetStuckGunState()
    local containers = { LocalPlayer.Character, LocalPlayer:FindFirstChildOfClass("Backpack") }
    for _, container in ipairs(containers) do
        if container then
            for _, tool in ipairs(container:GetChildren()) do
                if tool:IsA("Tool") and tool:GetAttribute("ToolType") == "Gun" then
                    if tool:GetAttribute("Local_IsShooting") == true then
                        tool:SetAttribute("Local_IsShooting", false)
                    end
                end
            end
        end
    end
end

resetStuckGunState()

local State = {
    Aimbot = true,
    MissChance = 0, -- 0 = always hit, 100 = always miss (near miss past target)
    WeaponMiss = {}, -- weaponId -> personal miss chance (0-100)
    MissWeapon = nil, -- currently selected exception for editing
    EquippedTool = nil,
    EffectiveMissChance = 0,
    TargetMode = DEFAULT_TARGET_MODE, -- "nearest" = closest enemy to player, "crosshair" = closest to aim
    MaxDistance = 5000,
    VisibleOnly = false,
    HitPart = "Body",
    Target = nil,
    PendingShot = nil,
    VisualRedirects = 0,

    ESP = true,
    ESPTags = true,
    ESPHealth = true,
    ESPWalls = true,
    ESPAllies = true,
    ESPDistance = 1000,

    SelectedItem = "MP5",
    AutoSelected = false,
    AutoWeapons = false,
    AutoMelee = false,
    AutoKeycard = true,
    AutoShield = false,
    AutoC4 = false,
    AutoFood = false,
}

local GunRemotes = ReplicatedStorage:FindFirstChild("GunRemotes") or ReplicatedStorage:WaitForChild("GunRemotes", 5)
local ShootEvent = GunRemotes and (GunRemotes:FindFirstChild("ShootEvent") or GunRemotes:WaitForChild("ShootEvent", 5))
if not ShootEvent then
    warn("[Nexus Hub] ShootEvent not found — aimbot disabled, ESP and UI still work.")
end

local GunTracersModule = nil
do
    local shared = ReplicatedStorage:FindFirstChild("SharedModules")
    local moduleScript = shared and shared:FindFirstChild("GunTracers")
    if moduleScript then
        local ok, result = pcall(require, moduleScript)
        if ok and type(result) == "table" then
            GunTracersModule = result
        end
    end
end

-- ============================================================
-- Team / target selection
-- ============================================================

local function getMyCharacter()
    local char = LocalPlayer.Character
    if not char then
        return nil
    end
    local hum = char:FindFirstChildOfClass("Humanoid")
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hum or hum.Health <= 0 or not hrp then
        return nil
    end
    return char, hum, hrp
end

local function getEquippedToolName()
    local char = LocalPlayer.Character
    if not char then
        return nil
    end
    for _, child in ipairs(char:GetChildren()) do
        if child:IsA("Tool") then
            return child.Name
        end
    end
    return nil
end

local function computeEffectiveMissChance(state, weapon)
    if weapon and state.WeaponMiss and state.WeaponMiss[weapon] ~= nil then
        return state.WeaponMiss[weapon]
    end
    return state.MissChance or 0
end

local function refreshEquippedCache(state)
    local weapon = getEquippedToolName()
    state.EquippedTool = weapon
    state.EffectiveMissChance = computeEffectiveMissChance(state, weapon)
    return weapon
end

-- Cached read-only lookup: safe to call inside the __namecall hook
-- (no :GetChildren / :IsA / other namecall calls).
local function getEffectiveMissChance(state)
    local cached = state.EffectiveMissChance
    if type(cached) == "number" then
        return cached
    end
    return computeEffectiveMissChance(state, state.EquippedTool)
end

local function isEnemy(player)
    if player == LocalPlayer then
        return false
    end

    local myTeam = LocalPlayer.Team
    local team = player.Team
    if not team then
        return false
    end
    local myTeamName = myTeam and myTeam.Name
    local teamName = team.Name
    if myTeam and team == myTeam then
        return false
    end
    if myTeamName and teamName == myTeamName then
        return false
    end
    if teamName == "Neutral" or myTeamName == "Neutral" then
        return false
    end

    local char = player.Character
    if not char then
        return false
    end

    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 then
        return false
    end

    if char:FindFirstChildOfClass("ForceField") then
        return false
    end

    -- Match Prison Life's GunController.canBeDamaged: only Guards cannot damage
    -- Inmates unless the Inmate is marked Hostile. Criminals can damage Inmates
    -- and Guards; teammates and Neutral are never valid targets.
    if myTeamName == "Guards" and teamName == "Inmates" then
        if char:GetAttribute("Hostile") ~= true then
            return false
        end
    end

    return true
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

local function hasLineOfSight(myChar, targetChar, fromPos, toPos)
    rayParams.FilterDescendantsInstances = { myChar, targetChar }
    local origin = fromPos
    for _ = 1, 6 do
        local delta = toPos - origin
        local dist = delta.Magnitude
        if dist < 0.05 then
            return true
        end
        local result = Workspace:Raycast(origin, delta, rayParams)
        if not result then
            return true
        end
        local inst = result.Instance
        if inst and inst:IsA("BasePart")
            and (inst.Transparency >= 0.5 or inst.Material == Enum.Material.Glass or string.find(inst.Name, "Glass") or string.find(inst.Name, "Window")) then
            origin = origin + (delta / dist) * (result.Distance + 0.05)
        else
            return false
        end
    end
    return false
end

local function getTargetPart(char, mode)
    local function basePart(name)
        local part = char:FindFirstChild(name)
        if part and part:IsA("BasePart") then
            return part
        end
        return nil
    end

    if mode == "Head" then
        return basePart("Head") or basePart("HumanoidRootPart")
    end

    if mode == "Body" then
        return basePart("HumanoidRootPart") or basePart("Torso") or basePart("UpperTorso") or basePart("Head")
    end

    local parts = {}
    for _, name in ipairs({ "Head", "HumanoidRootPart", "Torso", "UpperTorso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }) do
        local part = basePart(name)
        if part then
            table.insert(parts, part)
        end
    end
    if #parts == 0 then
        return basePart("HumanoidRootPart")
    end
    return parts[math.random(1, #parts)]
end

local function getMobileAimPoint()
    local playerGui = LocalPlayer:FindFirstChild("PlayerGui")
    local home = playerGui and playerGui:FindFirstChild("Home")
    local hud = home and home:FindFirstChild("hud")
    local mobileFrame = hud and hud:FindFirstChild("MobileGunFrame")
    local cursor = mobileFrame and mobileFrame:FindFirstChild("MobileCursor")
    if cursor and cursor:IsA("GuiObject") then
        local pos = cursor.Position
        local inset = GuiService:GetGuiInset()
        return pos.X.Offset + inset.X, pos.Y.Offset + inset.Y
    end
    return nil, nil
end

local function getAimScreenPoint()
    local cam = Workspace.CurrentCamera
    if not cam then
        return nil, nil
    end

    local viewport = cam.ViewportSize
    local x, y
    if IS_MOBILE then
        x, y = getMobileAimPoint()
        if not x or not y then
            x = viewport.X * 0.5
            y = viewport.Y * 0.5
        end
    elseif UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
        x = viewport.X * 0.5
        y = viewport.Y * 0.5
    else
        local mouse = UserInputService:GetMouseLocation()
        x = mouse.X
        y = mouse.Y
    end
    return x, y
end

local function getAimRay()
    local cam = Workspace.CurrentCamera
    if not cam then
        return nil, nil
    end
    local x, y = getAimScreenPoint()
    if not x or not y then
        return nil, nil
    end
    local ray = cam:ViewportPointToRay(x, y)
    return ray.Origin, ray.Direction
end

local function distanceToRay(pos, origin, dir)
    local vx, vy, vz = pos.X - origin.X, pos.Y - origin.Y, pos.Z - origin.Z
    local proj = vx * dir.X + vy * dir.Y + vz * dir.Z
    if proj < 0 then
        proj = 0
    end
    local cx, cy, cz = origin.X + dir.X * proj, origin.Y + dir.Y * proj, origin.Z + dir.Z * proj
    local dx, dy, dz = pos.X - cx, pos.Y - cy, pos.Z - cz
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end

local BODY_PART_NAMES = { "Head", "HumanoidRootPart", "Torso", "UpperTorso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }

local function getCrosshairScreenScore(char, cam, aimX, aimY)
    local bestScore = math.huge
    local bestPart = nil
    for _, name in ipairs(BODY_PART_NAMES) do
        local part = char:FindFirstChild(name)
        if part and part:IsA("BasePart") then
            local screen = cam:WorldToViewportPoint(part.Position)
            if screen.Z > 0 then
                local dx = screen.X - aimX
                local dy = screen.Y - aimY
                local d2 = dx * dx + dy * dy
                if d2 < bestScore then
                    bestScore = d2
                    bestPart = part
                end
            end
        end
    end
    return bestScore, bestPart
end

local function findNearestEnemy()
    local myChar, _, myHRP = getMyCharacter()
    if not myChar then
        return nil
    end

    local myPos = myHRP.Position
    local myHead = myChar:FindFirstChild("Head") or myHRP
    local crosshair = State.TargetMode == "crosshair"
    local cam = Workspace.CurrentCamera
    local aimX, aimY
    if crosshair then
        aimX, aimY = getAimScreenPoint()
        if not aimX or not aimY or not cam then
            crosshair = false
        end
    end

    local best = nil
    local bestScore = math.huge

    for _, player in ipairs(Players:GetPlayers()) do
        if isEnemy(player) then
            local char = player.Character
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            if hrp then
                local dist = (hrp.Position - myPos).Magnitude
                if dist <= State.MaxDistance then
                    local part = getTargetPart(char, State.HitPart)
                    if part then
                        local score
                        local visiblePart = part
                        if crosshair then
                            local screenScore, screenPart = getCrosshairScreenScore(char, cam, aimX, aimY)
                            if screenPart then
                                score = screenScore + dist * 0.0001
                                visiblePart = screenPart
                            end
                        else
                            score = dist
                        end
                        if score then
                            local visible = true
                            if State.VisibleOnly then
                                visible = hasLineOfSight(myChar, char, myHead.Position, visiblePart.Position)
                            end
                            if visible and score < bestScore then
                                best = {
                                    player = player,
                                    char = char,
                                    humanoid = char:FindFirstChildOfClass("Humanoid"),
                                    part = part,
                                    distance = dist,
                                }
                                bestScore = score
                            end
                        end
                    end
                end
            end
        end
    end

    return best
end

-- ============================================================
-- Silent Aim: intercept the normal ShootEvent:FireServer
-- ============================================================

-- Important: inside a __namecall hook, do not call Vector3:Cross / :Unit or
-- other namecall methods — some executors (including Real) fail on such nested
-- calls, which aborts shoot() in GunController and leaves Local_IsShooting
-- stuck at true forever. So only pure math and properties are used here.
local function makeMissShot(origin, targetPart, missMode, originalShot)
    local targetPos = targetPart.Position
    local tx, ty, tz = targetPos.X, targetPos.Y, targetPos.Z
    local ox, oy, oz = origin.X, origin.Y, origin.Z
    local dx, dy, dz = tx - ox, ty - oy, tz - oz
    local dist = math.sqrt(dx * dx + dy * dy + dz * dz)

    if dist < 0.001 then
        return { origin, Vector3.new(tx + 2.5, ty + 0.5, tz), nil }
    end

    local ux, uy, uz = dx / dist, dy / dist, dz / dist

    -- right = dir × (0, 1, 0) = (-uz, 0, ux)
    local rx, ry, rz = -uz, 0, ux
    local rmag = math.sqrt(rx * rx + ry * ry + rz * rz)
    if rmag < 0.001 then
        rx, ry, rz, rmag = 1, 0, 0, 1
    end
    rx, ry, rz = rx / rmag, ry / rmag, rz / rmag

    -- up = right × dir
    local upx, upy, upz = ry * uz - rz * uy, rz * ux - rx * uz, rx * uy - ry * ux

    local lateral = math.clamp(dist * 0.04, 5.0, 7.5)
    local overshoot = math.clamp(dist * 0.12, 6, 16)
    local side = (math.random() < 0.5) and -1 or 1
    local vertical = (math.random() * 2 - 1) * lateral * 0.25
    local along = dist + overshoot
    local missPos = Vector3.new(
        ox + ux * along + rx * (lateral * side) + upx * vertical,
        oy + uy * along + ry * (lateral * side) + upy * vertical,
        oz + uz * along + rz * (lateral * side) + upz * vertical
    )

    -- hitPart = nil is the normal "miss" format for ShootEvent.
    return { origin, missPos, nil }
end

local PENDING_TTL = 0.5

local function getPendingShot(state)
    local pending = state.PendingShot
    if pending and (os.clock() - (pending.created or 0)) <= PENDING_TTL then
        return pending
    end
    return nil
end

-- Called from the GunTracers wrapper BEFORE FireServer: picks the target and
-- the hit/miss decision once per shot (for shotguns, for all pellets), so the
-- visual tracer and the server bullet travel identically.
local function buildPendingShot(state, muzzlePos, originalLookAt)
    local target = state.Target
    if not target then
        return nil
    end

    local part = target.part
    if not part or not part.Parent then
        return nil
    end

    local hum = target.humanoid
    if hum and hum.Health <= 0 then
        return nil
    end

    local targetPos = part.Position
    refreshEquippedCache(state)
    local isHit = (math.random() * 100) >= getEffectiveMissChance(state)
    local pending

    if isHit then
        pending = {
            created = os.clock(),
            hit = true,
            target = target,
            targetPos = targetPos,
            shotPos = targetPos,
        }
    else
        local missShot = makeMissShot(muzzlePos, part, "near", nil)
        local missPos = (type(missShot) == "table" and missShot[2]) or targetPos
        pending = {
            created = os.clock(),
            hit = false,
            target = target,
            targetPos = targetPos,
            shotPos = missPos,
        }
    end

    state.PendingShot = pending
    state.VisualRedirects = (state.VisualRedirects or 0) + 1
    return pending
end

local function computeVisualAim(state, muzzlePos, originalLookAt)
    if state.TargetMode == "crosshair" then
        local ok, fresh = pcall(findNearestEnemy)
        if ok then
            state.Target = fresh
        end
    end

    local pending = getPendingShot(state)
    if not pending then
        pending = buildPendingShot(state, muzzlePos, originalLookAt)
    end
    if not pending then
        return nil
    end
    if pending.original then
        return originalLookAt
    end
    return pending.shotPos or originalLookAt
end

local function buildItemsFromPending(items, pending)
    if not pending or pending.original then
        return nil
    end

    local target = pending.target
    local part = target and target.part
    if not part or not part.Parent then
        return nil
    end

    local hum = target.humanoid
    if hum and hum.Health <= 0 then
        return nil
    end

    local newItems = {}
    for i = 1, #items do
        local shot = items[i]
        if type(shot) == "table" and shot[1] then
            if pending.hit then
                newItems[i] = { shot[1], pending.targetPos or part.Position, part }
            else
                newItems[i] = { shot[1], pending.shotPos, nil }
            end
        else
            newItems[i] = shot
        end
    end

    return newItems
end

local function redirectItems(items, state)
    -- Fallback path in case the tracer wrapper did not run.
    local target = state.Target
    if not target then
        return nil
    end

    local part = target.part
    if not part or not part.Parent then
        return nil
    end

    local hum = target.humanoid
    if hum and hum.Health <= 0 then
        return nil
    end

    local targetPos = part.Position
    local isHit = (math.random() * 100) >= getEffectiveMissChance(state)
    local newItems = {}

    for i = 1, #items do
        local shot = items[i]
        if type(shot) == "table" and shot[1] then
            if isHit then
                newItems[i] = { shot[1], targetPos, part }
            else
                newItems[i] = makeMissShot(shot[1], part, "near", shot)
            end
        else
            newItems[i] = shot
        end
    end

    return newItems
end

local function installAimHook()
    if not ShootEvent then
        return false, "ShootEvent not found in this game"
    end

    -- Reuse only the fixed hook (__PLSafeAimHook2).
    -- The old __PLSafeAimHook stays in the chain with Aimbot=false and simply
    -- passes the call through.
    if G.__PLSafeAimHook2 then
        G.__PLSafeAimHook2.State = State
        return true
    end

    if type(hookmetamethod) ~= "function" or type(newcclosure) ~= "function" or type(getnamecallmethod) ~= "function" then
        return false, "executor does not support hookmetamethod/newcclosure"
    end

    local oldNamecall
    local ok, err = pcall(function()
        oldNamecall = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
            local hookState = G.__PLSafeAimHook2 and G.__PLSafeAimHook2.State

            if hookState and hookState.Aimbot and self == ShootEvent and getnamecallmethod() == "FireServer" then
                local fromExecutor = (type(checkcaller) == "function") and checkcaller()
                if not fromExecutor then
                    local args = table.pack(...)
                    local items = args[1]
                    if type(items) == "table" and #items > 0 then
                        -- pcall is required: even an unexpected error must not
                        -- abort the normal shot and hang Local_IsShooting.
                        local pending = getPendingShot(hookState)
                        hookState.PendingShot = nil

                        local redirectOk, newItems
                        if pending then
                            redirectOk, newItems = pcall(buildItemsFromPending, items, pending)
                        else
                            redirectOk, newItems = pcall(redirectItems, items, hookState)
                        end

                        if redirectOk and type(newItems) == "table" then
                            args[1] = newItems
                            return oldNamecall(self, table.unpack(args, 1, args.n))
                        end
                    end
                end
            end

            return oldNamecall(self, ...)
        end))
    end)

    if not ok then
        return false, tostring(err)
    end

    G.__PLSafeAimHook2 = {
        State = State,
        Old = oldNamecall,
    }
    return true
end

local function isLocalShotOrigin(muzzlePos)
    -- GunTracers is also called for other players' shots (ClientReplicator),
    -- so redirect only tracers that start at our own character
    -- (local GunController).
    local _, _, myHRP = getMyCharacter()
    if not myHRP or not muzzlePos then
        return false
    end
    local dx = muzzlePos.X - myHRP.Position.X
    local dy = muzzlePos.Y - myHRP.Position.Y
    local dz = muzzlePos.Z - myHRP.Position.Z
    return (dx * dx + dy * dy + dz * dz) <= 400 -- 20 studs
end

local function installTracerHook()
    -- Remove old wrappers if the script was restarted.
    if G.__PLSafeTracersHooked then
        local previous = G.__PLSafeTracersHooked
        if previous.Module then
            for name, original in pairs(previous.Originals or {}) do
                previous.Module[name] = original
            end
        end
        G.__PLSafeTracersHooked = nil
    end

    if type(GunTracersModule) ~= "table" then
        return false, "GunTracers module not found"
    end

    local originals = {}
    for _, name in ipairs({ "createBullet", "createSniper", "createTaser" }) do
        local original = GunTracersModule[name]
        if type(original) == "function" then
            originals[name] = original
            GunTracersModule[name] = function(a, lookAt, ...)
                local hookState = G.__PLSafeAimHook2 and G.__PLSafeAimHook2.State
                if hookState and hookState.Aimbot and isLocalShotOrigin(a) then
                    local ok, newLookAt = pcall(computeVisualAim, hookState, a, lookAt)
                    if ok and typeof(newLookAt) == "Vector3" then
                        return original(a, newLookAt, ...)
                    end
                end
                return original(a, lookAt, ...)
            end
        end
    end

    G.__PLSafeTracersHooked = {
        Module = GunTracersModule,
        Originals = originals,
    }
    return true
end

-- ============================================================
-- ESP / player highlighting (client-side only, no remotes)
-- ============================================================

local espEntries = {}
local espConn = nil

local function destroyEntry(player)
    local entry = espEntries[player]
    if not entry then
        return
    end
    espEntries[player] = nil
    if entry.highlight then
        entry.highlight:Destroy()
    end
    if entry.gui then
        entry.gui:Destroy()
    end
end

local function clearESP()
    local players = {}
    for player in pairs(espEntries) do
        table.insert(players, player)
    end
    for _, player in ipairs(players) do
        destroyEntry(player)
    end
end

local function getPlayerVisual(player, enemy)
    local myTeam = LocalPlayer.Team
    local team = player.Team

    if enemy then
        return Color3.fromRGB(255, 70, 70), "enemy"
    end

    if myTeam and team == myTeam then
        return Color3.fromRGB(0, 180, 255), "ally"
    end

    if myTeam and myTeam.Name == "Guards" and team and team.Name == "Inmates" then
        return Color3.fromRGB(255, 175, 60), "inmate"
    end

    return Color3.fromRGB(180, 180, 180), "neutral"
end

local function createESPEntry(player, char, hrp, color)
    local highlight = Instance.new("Highlight")
    highlight.Name = "PL_SafeHighlight"
    highlight.Adornee = char
    highlight.Parent = char
    highlight.FillTransparency = 0.6
    highlight.OutlineTransparency = 0
    highlight.DepthMode = State.ESPWalls and Enum.HighlightDepthMode.AlwaysOnTop or Enum.HighlightDepthMode.Occluded

    local head = char:FindFirstChild("Head") or hrp

    local gui = Instance.new("BillboardGui")
    gui.Name = "PL_SafeTag"
    gui.Adornee = head
    gui.Parent = head
    gui.Size = UDim2.fromOffset(220, 48)
    gui.StudsOffset = Vector3.new(0, 2.4, 0)
    gui.AlwaysOnTop = State.ESPWalls
    gui.MaxDistance = State.ESPDistance
    gui.Enabled = State.ESPTags
    gui.ResetOnSpawn = false

    local nameLabel = Instance.new("TextLabel")
    nameLabel.Name = "Name"
    nameLabel.BackgroundTransparency = 1
    nameLabel.BorderSizePixel = 0
    nameLabel.Position = UDim2.new(0, 0, 0, 0)
    nameLabel.Size = UDim2.new(1, 0, 0, 20)
    nameLabel.Font = Enum.Font.GothamBold
    nameLabel.TextSize = 13
    nameLabel.TextStrokeTransparency = 0.25
    nameLabel.TextStrokeColor3 = Color3.new(0, 0, 0)
    nameLabel.TextColor3 = color
    nameLabel.Text = player.DisplayName or player.Name
    nameLabel.Parent = gui

    local infoLabel = Instance.new("TextLabel")
    infoLabel.Name = "Info"
    infoLabel.BackgroundTransparency = 1
    infoLabel.BorderSizePixel = 0
    infoLabel.Position = UDim2.new(0, 0, 0, 19)
    infoLabel.Size = UDim2.new(1, 0, 0, 16)
    infoLabel.Font = Enum.Font.GothamMedium
    infoLabel.TextSize = 11
    infoLabel.TextStrokeTransparency = 0.35
    infoLabel.TextStrokeColor3 = Color3.new(0, 0, 0)
    infoLabel.TextColor3 = color
    infoLabel.Text = ""
    infoLabel.Parent = gui

    local barBg = Instance.new("Frame")
    barBg.Name = "HealthBg"
    barBg.BackgroundColor3 = Color3.fromRGB(18, 18, 18)
    barBg.BackgroundTransparency = 0.25
    barBg.BorderSizePixel = 0
    barBg.Position = UDim2.new(0.12, 0, 1, -10)
    barBg.Size = UDim2.new(0.76, 0, 0, 5)
    barBg.Parent = gui

    local barCorner = Instance.new("UICorner")
    barCorner.CornerRadius = UDim.new(1, 0)
    barCorner.Parent = barBg

    local barFill = Instance.new("Frame")
    barFill.Name = "HealthFill"
    barFill.BackgroundColor3 = Color3.fromRGB(70, 220, 100)
    barFill.BorderSizePixel = 0
    barFill.Size = UDim2.new(1, 0, 1, 0)
    barFill.Parent = barBg

    local fillCorner = Instance.new("UICorner")
    fillCorner.CornerRadius = UDim.new(1, 0)
    fillCorner.Parent = barFill

    return {
        char = char,
        head = head,
        hrp = hrp,
        highlight = highlight,
        gui = gui,
        nameLabel = nameLabel,
        infoLabel = infoLabel,
        barBg = barBg,
        barFill = barFill,
    }
end

local function setIfChanged(inst, prop, value)
    if inst[prop] ~= value then
        inst[prop] = value
    end
end

local function updatePlayerESP(player, myPos)
    if player == LocalPlayer then
        destroyEntry(player)
        return
    end

    local char = player.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local enemy = isEnemy(player)
    local show = State.ESPAllies or enemy
    local dist = (myPos and hrp) and (hrp.Position - myPos).Magnitude or math.huge

    if char and hum and hum.Health > 0 and hrp and show and dist <= State.ESPDistance then
        local color, role = getPlayerVisual(player, enemy)
        local entry = espEntries[player]

        if entry and entry.char ~= char then
            destroyEntry(player)
            entry = nil
        end

        if not entry then
            entry = createESPEntry(player, char, hrp, color)
            espEntries[player] = entry
        end

        setIfChanged(entry.highlight, "FillColor", color)
        setIfChanged(entry.highlight, "OutlineColor", color:Lerp(Color3.new(1, 1, 1), 0.35))
        setIfChanged(entry.highlight, "FillTransparency", 0.6)
        setIfChanged(entry.highlight, "OutlineTransparency", 0)
        setIfChanged(entry.highlight, "DepthMode", State.ESPWalls and Enum.HighlightDepthMode.AlwaysOnTop or Enum.HighlightDepthMode.Occluded)

        if entry.head.Parent ~= char then
            local newHead = char:FindFirstChild("Head") or hrp
            if newHead ~= entry.head then
                entry.head = newHead
                entry.gui.Parent = newHead
                entry.gui.Adornee = newHead
            end
        end

        setIfChanged(entry.gui, "AlwaysOnTop", State.ESPWalls)
        setIfChanged(entry.gui, "MaxDistance", State.ESPDistance)
        setIfChanged(entry.gui, "Enabled", State.ESPTags)
        setIfChanged(entry.nameLabel, "Text", player.DisplayName or player.Name)
        setIfChanged(entry.nameLabel, "TextColor3", color)
        local infoText = string.format("%s • %s • %d studs", player.Team and player.Team.Name or "?", tostring(role or "?"), math.floor(dist + 0.5))
        setIfChanged(entry.infoLabel, "Text", infoText)
        setIfChanged(entry.infoLabel, "TextColor3", color)

        setIfChanged(entry.barBg, "Visible", State.ESPHealth)
        local ratio = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
        setIfChanged(entry.barFill, "Size", UDim2.new(ratio, 0, 1, 0))
        local barColor
        if ratio > 0.5 then
            barColor = Color3.fromRGB(70, 220, 100)
        elseif ratio > 0.25 then
            barColor = Color3.fromRGB(255, 190, 60)
        else
            barColor = Color3.fromRGB(255, 70, 70)
        end
        setIfChanged(entry.barFill, "BackgroundColor3", barColor)
    else
        destroyEntry(player)
    end
end

local function updateESP()
    if not State.ESP then
        clearESP()
        return
    end

    local _, _, myHRP = getMyCharacter()
    local myPos = myHRP and myHRP.Position or nil

    for _, player in ipairs(Players:GetPlayers()) do
        local ok, err = pcall(updatePlayerESP, player, myPos)
        if not ok then
            G.__PLSafeLastError = "ESP " .. player.Name .. ": " .. tostring(err)
            destroyEntry(player)
        end
    end
end

-- ============================================================
-- Rayfield loading
-- ============================================================

local function fetchSource(url)
    local ok, body = pcall(function()
        return game:HttpGet(url)
    end)
    if ok and type(body) == "string" and #body > 1000 then
        return body
    end

    local req = (syn and syn.request) or (http and http.request) or http_request or request
    if type(req) == "function" then
        local ok2, res = pcall(req, { Url = url, Method = "GET" })
        if ok2 and type(res) == "table" then
            local body2 = res.Body or res.body
            if type(body2) == "string" and #body2 > 1000 then
                return body2
            end
        end
    end

    return nil
end

local rayfieldSource = nil
for _, url in ipairs({
    "https://sirius.menu/rayfield",
    "https://raw.githubusercontent.com/jensonhirst/Rayfield/main/source",
    "https://raw.githubusercontent.com/SiriusSoftwareLtd/Rayfield/main/source",
}) do
    rayfieldSource = fetchSource(url)
    if rayfieldSource then
        break
    end
end

if not rayfieldSource then
    warn("[Nexus Hub] Failed to download Rayfield. Check your internet/executor.")
    return
end

local rayfieldChunk, compileErr = loadstring(rayfieldSource)
if not rayfieldChunk then
    warn("[Nexus Hub] Rayfield compile error: " .. tostring(compileErr))
    return
end

local okRayfield, Rayfield = pcall(rayfieldChunk)
if not okRayfield or type(Rayfield) ~= "table" then
    warn("[Nexus Hub] Rayfield start error: " .. tostring(Rayfield))
    return
end

-- ============================================================
-- Rayfield menu
-- ============================================================

local ITEM_DEFS = {
    { id = "MP5", key = "it_mp5", group = "weapons" },
    { id = "Remington 870", key = "it_remington", group = "weapons" },
    { id = "AK-47", key = "it_ak", group = "weapons" },
    { id = "M4A1", key = "it_m4", group = "weapons" },
    { id = "FAL", key = "it_fal", group = "weapons" },
    { id = "M700", key = "it_m700", group = "weapons" },
    { id = "Revolver", key = "it_revolver", group = "weapons" },
    { id = "Riot Shield", key = "it_shield", group = "shield" },
    { id = "Crude Knife", key = "it_knife", group = "melee" },
    { id = "Hammer", key = "it_hammer", group = "melee" },
    { id = "Key card", key = "it_keycard", group = "keycard" },
    { id = "C4 Explosive", key = "it_c4", group = "c4" },
    { id = "Food", key = "it_food", group = "food" },
    { id = "Soda", key = "it_soda", group = "food" },
}

local function optionMatches(value, key)
    if value == key or value == L(key) then
        return true
    end
    for _, pack in pairs(Locales) do
        if pack[key] == value then
            return true
        end
    end
    return false
end

local function getItemDefById(id)
    for _, def in ipairs(ITEM_DEFS) do
        if def.id == id then
            return def
        end
    end
    return nil
end

local function findItemDefByLabel(label)
    for _, def in ipairs(ITEM_DEFS) do
        if label == def.id or label == L(def.key) then
            return def
        end
    end
    for _, pack in pairs(Locales) do
        for _, def in ipairs(ITEM_DEFS) do
            if pack[def.key] == label then
                return def
            end
        end
    end
    return nil
end

local MISS_WEAPON_DEFS = {
    { id = "Taser", key = "it_taser" },
    { id = "M9", key = "it_m9" },
    { id = "MP5", key = "it_mp5" },
    { id = "Remington 870", key = "it_remington" },
    { id = "AK-47", key = "it_ak" },
    { id = "M4A1", key = "it_m4" },
    { id = "FAL", key = "it_fal" },
    { id = "M700", key = "it_m700" },
    { id = "Revolver", key = "it_revolver" },
}

local function findMissWeaponByLabel(label)
    for _, def in ipairs(MISS_WEAPON_DEFS) do
        if label == def.id or label == L(def.key) then
            return def
        end
    end
    for _, pack in pairs(Locales) do
        for _, def in ipairs(MISS_WEAPON_DEFS) do
            if pack[def.key] == label then
                return def
            end
        end
    end
    return nil
end

local function getMissWeaponDef(id)
    for _, def in ipairs(MISS_WEAPON_DEFS) do
        if def.id == id then
            return def
        end
    end
    return nil
end

local MISS_FILE = "NexusHub/PrisonLife_miss.json"

local function loadWeaponMiss()
    local data = {}
    local ok = pcall(function()
        if type(isfile) == "function" and type(readfile) == "function" and isfile(MISS_FILE) then
            local raw = readfile(MISS_FILE)
            local decoded = HttpService:JSONDecode(raw)
            if type(decoded) == "table" then
                for id, chance in pairs(decoded) do
                    if type(id) == "string" and type(chance) == "number" then
                        data[id] = math.clamp(chance, 0, 100)
                    end
                end
            end
        end
    end)
    if not ok then
        return {}
    end
    return data
end

local function saveWeaponMiss()
    pcall(function()
        if type(writefile) == "function" then
            if type(makefolder) == "function" then
                pcall(makefolder, "NexusHub")
            end
            writefile(MISS_FILE, HttpService:JSONEncode(State.WeaponMiss or {}))
        end
    end)
end

State.WeaponMiss = loadWeaponMiss()

-- One-time migration from the old single-exception Rayfield flags.
pcall(function()
    if next(State.WeaponMiss) ~= nil then
        return
    end
    if type(isfile) ~= "function" or type(readfile) ~= "function" then
        return
    end
    local cfgPath = "NexusHub/PrisonLife.rfld"
    if not isfile(cfgPath) then
        return
    end
    local decoded = HttpService:JSONDecode(readfile(cfgPath))
    if type(decoded) ~= "table" then
        return
    end
    local oldWeapon = decoded.AimMissWeapon
    local oldChance = decoded.AimWeaponMissChance
    local label = type(oldWeapon) == "table" and oldWeapon[1] or oldWeapon
    if type(label) ~= "string" or type(oldChance) ~= "number" then
        return
    end
    local def = findMissWeaponByLabel(label)
    if def then
        State.WeaponMiss[def.id] = math.clamp(oldChance, 0, 100)
        saveWeaponMiss()
    end
end)

local Remotes = ReplicatedStorage:FindFirstChild("Remotes")
local InteractWithItem = Remotes and Remotes:FindFirstChild("InteractWithItem")
local GiverPressed = Remotes and Remotes:FindFirstChild("GiverPressed")

local function getLocalInventory()
    local inv = {}
    local char = LocalPlayer.Character
    if char then
        for _, c in ipairs(char:GetChildren()) do
            if c:IsA("Tool") then
                inv[c.Name] = c
            end
        end
    end
    local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
    if bp then
        for _, c in ipairs(bp:GetChildren()) do
            if c:IsA("Tool") then
                inv[c.Name] = c
            end
        end
    end
    return inv
end

local function hasItem(itemName)
    local inv = getLocalInventory()
    if inv[itemName] then
        return true
    end
    if itemName == "C4 Explosive" and inv["C4"] then
        return true
    end
    if itemName == "Food" and (inv["Breakfast"] or inv["Lunch"] or inv["Dinner"]) then
        return true
    end
    return false
end

local MEAL_NAMES = { Breakfast = true, Lunch = true, Dinner = true }

local function matchesItemName(name, itemName)
    if name == itemName then
        return true
    end
    return itemName == "Food" and MEAL_NAMES[name] == true
end

local WEAPON_TEAM = {
    ["MP5"] = "Guards",
    ["M4A1"] = "Guards",
    ["Riot Shield"] = "Guards",
    ["M9"] = "Guards",
    ["AK-47"] = "Criminals",
    ["FAL"] = "Criminals",
    ["C4 Explosive"] = "Criminals",
    ["Remington 870"] = "Both",
    ["M700"] = "Both",
    ["Revolver"] = "Both",
}

local function teamAllowsItem(itemName)
    local required = WEAPON_TEAM[itemName]
    if not required then
        return true
    end
    local team = LocalPlayer.Team
    local teamName = team and team.Name
    if required == "Both" then
        return teamName == "Guards" or teamName == "Criminals"
    end
    return teamName == required
end

local GAMEPASS_IDS = {
    ["Riot Police"] = { 643697197, 96651 },
    ["Mafia"] = { 1443271 },
    ["Sniper"] = { 699360089 },
}

local gamepassOwnedCache = {}

local function ownsGamepass(passName)
    if not passName then
        return true
    end
    local cached = gamepassOwnedCache[passName]
    if cached ~= nil then
        return cached
    end
    local ids = GAMEPASS_IDS[passName]
    local owned = false
    if ids then
        for _, id in ipairs(ids) do
            local ok, res = pcall(function()
                return MarketplaceService:UserOwnsGamePassAsync(LocalPlayer.UserId, id)
            end)
            if ok and res then
                owned = true
                break
            end
        end
    else
        owned = true
    end
    gamepassOwnedCache[passName] = owned
    return owned
end

local function itemRequiredGamepass(itemName)
    local root = Workspace:FindFirstChild("Prison_ITEMS")
    local giverFolder = root and root:FindFirstChild("giver")
    if giverFolder then
        for _, model in ipairs(giverFolder:GetChildren()) do
            if matchesItemName(model.Name, itemName) then
                local required = model:GetAttribute("RequiredGamepass")
                if required then
                    return required
                end
            end
        end
    end
    return nil
end

local function giverTeamAllowed(inst)
    local myTeam = LocalPlayer.Team
    if not myTeam then
        return true
    end
    local hasTeamTag = false
    for _, tag in ipairs(CollectionService:GetTags(inst)) do
        if tag == "Team_Any" or tag == "Team_" .. myTeam.Name then
            return true
        end
        if string.sub(tag, 1, 5) == "Team_" then
            hasTeamTag = true
        end
    end
    return not hasTeamTag
end

local PICKUP_RANGE = 11.5

local function itemAllowedRegion(itemName, part, dist, allowAnyRegion)
    if allowAnyRegion then
        return true
    end
    if itemName == "Food" or itemName == "Soda" or itemName == "Key card" then
        return true
    end
    if dist <= PICKUP_RANGE then
        return true
    end
    local myTeam = LocalPlayer.Team
    local teamName = myTeam and myTeam.Name
    if teamName == "Criminals" then
        return part.Position.X < 0
    elseif teamName == "Guards" or teamName == "Inmates" then
        return part.Position.X >= 0
    end
    return true
end

local function findMapItem(itemName, maxDistance, allowAnyRegion)
    if not teamAllowsItem(itemName) then
        return nil
    end
    local requiredPass = itemRequiredGamepass(itemName)
    if requiredPass and not ownsGamepass(requiredPass) then
        return nil
    end

    local _, _, myHRP = getMyCharacter()
    local myPos = myHRP and myHRP.Position
    local best = nil
    local bestDist = math.huge

    local function nearestPickupPart(inst)
        local bestPart, bestPartDist = nil, math.huge
        local fallback, fallbackDist = nil, math.huge
        for _, d in ipairs(inst:GetDescendants()) do
            if d:IsA("BasePart") then
                local dist = myPos and (d.Position - myPos).Magnitude or 0
                if dist < fallbackDist then
                    fallback, fallbackDist = d, dist
                end
                if d.Name == "ITEMPICKUP" and dist < bestPartDist then
                    bestPart, bestPartDist = d, dist
                end
            end
        end
        return bestPart or fallback
    end

    local function consider(candidate)
        if not candidate or not candidate.part or not candidate.part.Parent then
            return
        end
        if candidate.object and not giverTeamAllowed(candidate.object) then
            return
        end
        local dist = myPos and (candidate.part.Position - myPos).Magnitude or 0
        if maxDistance and dist > maxDistance then
            return
        end
        if not itemAllowedRegion(itemName, candidate.part, dist, allowAnyRegion) then
            return
        end
        if dist < bestDist then
            best = candidate
            bestDist = dist
        end
    end

    for _, tag in ipairs({ "TouchGiver", "Giver" }) do
        for _, inst in ipairs(CollectionService:GetTagged(tag)) do
            if inst:IsDescendantOf(Workspace) and matchesItemName(inst:GetAttribute("ToolName"), itemName) then
                consider({
                    kind = "giver",
                    object = inst,
                    part = nearestPickupPart(inst),
                    tag = tag,
                })
            end
        end
    end

    local root = Workspace:FindFirstChild("Prison_ITEMS")
    if root then
        for _, folderName in ipairs({ "giver", "single" }) do
            local folder = root:FindFirstChild(folderName)
            if folder then
                for _, model in ipairs(folder:GetChildren()) do
                    if matchesItemName(model.Name, itemName) then
                        consider({
                            kind = "item",
                            object = model,
                            part = nearestPickupPart(model),
                        })
                    end
                end
            end
        end
    end

    for _, child in ipairs(Workspace:GetChildren()) do
        if child:IsA("Tool") and matchesItemName(child.Name, itemName) and not Players:GetPlayerFromCharacter(child.Parent) then
            consider({
                kind = "tool",
                object = child,
                part = child:FindFirstChild("Handle") or child:FindFirstChildWhichIsA("BasePart", true),
            })
        end
    end

    if itemName == "Soda" and not best then
        local vm = Workspace:FindFirstChild("vending machine")
        local button = vm and vm:FindFirstChild("Soda")
        if button and button:IsA("BasePart") and CollectionService:HasTag(button, "VendingMachineButton") then
            consider({
                kind = "vending",
                object = button,
                part = button,
            })
        end
    end

    return best
end

local function tryPickupItem(itemName, found)
    found = found or findMapItem(itemName)
    if not found then
        return false, "not_found"
    end

    if found.kind == "giver" then
        if GiverPressed and GiverPressed:IsA("RemoteEvent") then
            local ok, err = pcall(function()
                GiverPressed:FireServer(found.object)
            end)
            return ok, ok and "sent" or tostring(err)
        end
        return false, "no_giver_remote"
    end

    if found.kind == "item" then
        if InteractWithItem and InteractWithItem:IsA("RemoteFunction") then
            local ok, res = pcall(function()
                return InteractWithItem:InvokeServer(found.part)
            end)
            return ok, ok and res or tostring(res)
        end
        return false, "no_interact_remote"
    end

    if found.kind == "vending" then
        if InteractWithItem and InteractWithItem:IsA("RemoteFunction") then
            local ok, res = pcall(function()
                return InteractWithItem:InvokeServer(found.part)
            end)
            return ok, ok and res or tostring(res)
        end
        return false, "no_interact_remote"
    end

    if found.kind == "tool" then
        if InteractWithItem and InteractWithItem:IsA("RemoteFunction") then
            local ok, res = pcall(function()
                return InteractWithItem:InvokeServer(found.part)
            end)
            if ok and res then
                return true, res
            end
        end
        if GiverPressed and GiverPressed:IsA("RemoteEvent") then
            local ok, err = pcall(function()
                GiverPressed:FireServer(found.object)
            end)
            return ok, ok and "sent" or tostring(err)
        end
    end

    return false, "no_remote"
end

local function itemDisplayName(itemId)
    local def = getItemDefById(itemId)
    return def and L(def.key) or tostring(itemId)
end

local function notifyItem(titleKey, contentKey, ...)
    Rayfield:Notify({
        Title = L(titleKey),
        Content = L(contentKey, ...),
        Duration = 5,
        Image = 4483362458,
    })
end

local pickupBusy = false
local PICKUP_TP_SETTLE = 0.13
local PICKUP_FIRE_SETTLE = 0.18
local currentPickupSession = nil
local endSilentPickupSession

local function createPickupVisualClone(char)
    local wasArchivable = char.Archivable
    if not wasArchivable then
        pcall(function()
            char.Archivable = true
        end)
    end
    local ok, clone = pcall(function()
        return char:Clone()
    end)
    if not wasArchivable then
        pcall(function()
            char.Archivable = false
        end)
    end
    if not ok or not clone then
        return nil
    end
    clone.Name = "PL_SilentPickupVisual"
    for _, d in ipairs(clone:GetDescendants()) do
        if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("ModuleScript") or d:IsA("Humanoid") or d:IsA("Animator") then
            d:Destroy()
        elseif d:IsA("BasePart") then
            pcall(function()
                d.Anchored = true
                d.CanCollide = false
                d.CanTouch = false
                d.CanQuery = false
                d.Massless = true
                d.LocalTransparencyModifier = 0
            end)
        end
    end
    return clone
end

local function beginSilentPickupSession(char, hrp)
    if currentPickupSession then
        pcall(endSilentPickupSession, currentPickupSession)
    end
    local cam = Workspace.CurrentCamera
    local session = {
        char = char,
        startedAt = os.clock(),
        ended = false,
        savedPivot = char:GetPivot(),
        savedVel = hrp and hrp.AssemblyLinearVelocity or nil,
        savedAngVel = hrp and hrp.AssemblyAngularVelocity or nil,
        camera = cam,
        savedCameraType = cam and cam.CameraType or nil,
        savedCameraCFrame = cam and cam.CFrame or nil,
        hidden = {},
        clone = nil,
    }
    if cam then
        pcall(function()
            cam.CameraType = Enum.CameraType.Scriptable
            cam.CFrame = session.savedCameraCFrame
        end)
    end
    session.clone = createPickupVisualClone(char)
    if session.clone then
        pcall(function()
            session.clone.Parent = Workspace
        end)
    end
    for _, d in ipairs(char:GetDescendants()) do
        if d:IsA("BasePart") then
            session.hidden[d] = d.LocalTransparencyModifier
            pcall(function()
                d.LocalTransparencyModifier = 1
            end)
        end
    end
    currentPickupSession = session
    return session
end

endSilentPickupSession = function(session)
    if not session or session.ended then
        return
    end
    session.ended = true
    if currentPickupSession == session then
        currentPickupSession = nil
    end
    if session.clone then
        pcall(function()
            session.clone:Destroy()
        end)
        session.clone = nil
    end
    local char = session.char
    if char and char.Parent then
        for d, old in pairs(session.hidden) do
            if d and d.Parent then
                pcall(function()
                    d.LocalTransparencyModifier = old
                end)
            end
        end
        if LocalPlayer.Character == char then
            pcall(function()
                char:PivotTo(session.savedPivot)
            end)
            local hrp = char:FindFirstChild("HumanoidRootPart")
            if hrp then
                if session.savedVel then
                    pcall(function()
                        hrp.AssemblyLinearVelocity = session.savedVel
                    end)
                end
                if session.savedAngVel then
                    pcall(function()
                        hrp.AssemblyAngularVelocity = session.savedAngVel
                    end)
                end
            end
        end
    end
    local cam = session.camera
    if cam and session.savedCameraType then
        pcall(function()
            if session.savedCameraCFrame then
                cam.CFrame = session.savedCameraCFrame
            end
            cam.CameraType = session.savedCameraType
        end)
    end
end

local function checkPickupWatchdog()
    local session = currentPickupSession
    if not session then
        return
    end
    if session.ended then
        currentPickupSession = nil
        return
    end
    if LocalPlayer.Character ~= session.char
        or not session.char
        or not session.char.Parent
        or (os.clock() - (session.startedAt or 0)) > 1.5 then
        pcall(endSilentPickupSession, session)
    end
end

local function isPlayerIdle(char, hrp, hum)
    if not char or not hrp or not hum or hum.Health <= 0 then
        return false
    end
    local md = hum.MoveDirection
    if md.X * md.X + md.Y * md.Y + md.Z * md.Z > 0.0025 then
        return false
    end
    local vel = hrp.AssemblyLinearVelocity
    if vel.X * vel.X + vel.Z * vel.Z > 4 then
        return false
    end
    local state = hum:GetState()
    if state == Enum.HumanoidStateType.Freefall or state == Enum.HumanoidStateType.Jumping then
        return false
    end
    return true
end

local function startPickupRemote(itemName, found)
    if found.kind == "giver" then
        if GiverPressed and GiverPressed:IsA("RemoteEvent") then
            local ok, err = pcall(function()
                GiverPressed:FireServer(found.object)
            end)
            return { done = true, event = true, ok = ok, res = ok and "sent" or tostring(err) }
        end
        return { done = true, ok = false, res = "no_giver_remote" }
    end
    if (found.kind == "item" or found.kind == "vending" or found.kind == "tool")
        and InteractWithItem and InteractWithItem:IsA("RemoteFunction") then
        local result = { done = false }
        task.spawn(function()
            local ok, res = pcall(function()
                return InteractWithItem:InvokeServer(found.part)
            end)
            result.done = true
            result.ok = ok
            result.res = res
        end)
        return result
    end
    local ok, res = tryPickupItem(itemName, found)
    return { done = true, ok = ok, res = res }
end

local function pickupItemSilently(itemName, allowAnyRegion)
    if hasItem(itemName) then
        return true, "have"
    end

    local found = findMapItem(itemName, nil, allowAnyRegion)
    if not found then
        return false, "not_found"
    end

    local char, _, hrp = getMyCharacter()
    if not char or not hrp then
        return false, "no_char"
    end

    local within = (found.part.Position - hrp.Position).Magnitude <= PICKUP_RANGE
    if within then
        local ok, res = tryPickupItem(itemName, found)
        local deadline = os.clock() + 0.12
        while os.clock() < deadline do
            if hasItem(itemName) then
                return true, "got"
            end
            task.wait()
        end
        if hasItem(itemName) then
            return true, "got"
        end
        return ok, res
    end

    local session = beginSilentPickupSession(char, hrp)
    local remote = nil
    local got = false
    local okAll, errAll = pcall(function()
        char:PivotTo(CFrame.new(found.part.Position + Vector3.new(0, -9.5, 0)))
        task.wait(PICKUP_TP_SETTLE)
        remote = startPickupRemote(itemName, found)
        if found.kind == "giver" then
            local deadline = os.clock() + 0.12
            while os.clock() < deadline do
                if hasItem(itemName) then
                    got = true
                    break
                end
                task.wait()
            end
        else
            task.wait(PICKUP_FIRE_SETTLE)
        end
    end)
    endSilentPickupSession(session)

    if not okAll then
        return false, tostring(errAll)
    end
    if got or hasItem(itemName) then
        return true, "got"
    end

    if remote and not remote.done then
        local deadline = os.clock() + 0.45
        while os.clock() < deadline do
            if hasItem(itemName) then
                return true, "got"
            end
            if remote.done then
                break
            end
            task.wait()
        end
    end
    if hasItem(itemName) then
        return true, "got"
    end
    if remote then
        if remote.done then
            return remote.ok == true, remote.res
        end
        return true, "pending"
    end
    return false, "no_remote"
end

local function takeSelectedItem(showNotify)
    local itemId = State.SelectedItem
    if not itemId then
        return
    end

    if hasItem(itemId) then
        if showNotify then
            notifyItem("ni_have_t", "ni_have_c", itemDisplayName(itemId))
        end
        return
    end

    local found = findMapItem(itemId, nil, true)
    if not found then
        if showNotify then
            notifyItem("ni_missing_t", "ni_missing_c")
        end
        return
    end

    task.spawn(function()
        while pickupBusy do
            task.wait(0.1)
        end
        pickupBusy = true
        local ok, res = pcall(pickupItemSilently, itemId, true)
        pickupBusy = false
        if showNotify then
            if hasItem(itemId) then
                notifyItem("ni_got_t", "ni_got_c", itemDisplayName(itemId))
            elseif ok then
                notifyItem("ni_requested_t", "ni_requested_c", itemDisplayName(itemId))
            else
                notifyItem("ni_failed_t", "ni_failed_c")
            end
        end
    end)
end

local function getAutoPickupNames()
    local names = {}
    local seen = {}
    local function add(name)
        if name and not seen[name] then
            seen[name] = true
            table.insert(names, name)
        end
    end

    if State.AutoSelected and State.SelectedItem and teamAllowsItem(State.SelectedItem) then
        add(State.SelectedItem)
    end

    for _, def in ipairs(ITEM_DEFS) do
        local enabled = (def.group == "weapons" and State.AutoWeapons)
            or (def.group == "melee" and State.AutoMelee)
            or (def.group == "keycard" and State.AutoKeycard)
            or (def.group == "shield" and State.AutoShield)
            or (def.group == "c4" and State.AutoC4)
            or (def.group == "food" and State.AutoFood)
        if enabled and teamAllowsItem(def.id) then
            add(def.id)
        end
    end

    return names
end

local autoPickupAccum = 0
local autoPickupLast = {}
local autoPickupFailCount = {}

local function updateAutoPickup(dt)
    local anyEnabled = State.AutoSelected or State.AutoWeapons
        or State.AutoMelee or State.AutoKeycard or State.AutoShield or State.AutoC4 or State.AutoFood
    if not anyEnabled then
        autoPickupAccum = 0
        return
    end
    if pickupBusy then
        return
    end

    autoPickupAccum = autoPickupAccum + dt
    local interval = IS_MOBILE and 0.25 or 0.12
    if autoPickupAccum < interval then
        return
    end
    autoPickupAccum = 0

    local myChar, myHum, myHRP = getMyCharacter()
    if not myChar or not myHRP or not myHum then
        return
    end

    local idle = isPlayerIdle(myChar, myHRP, myHum)
    local now = os.clock()
    local inv = getLocalInventory()
    local todo = {}
    for _, itemId in ipairs(getAutoPickupNames()) do
        if not inv[itemId] and (autoPickupLast[itemId] or 0) <= now then
            local found = findMapItem(itemId)
            if found then
                local dist = (found.part.Position - myHRP.Position).Magnitude
                if dist <= PICKUP_RANGE or idle then
                    table.insert(todo, itemId)
                end
            end
        end
    end
    if #todo == 0 then
        return
    end

    pickupBusy = true
    task.spawn(function()
        local okAll, errAll = pcall(function()
            for _, itemId in ipairs(todo) do
                if not hasItem(itemId) then
                    local passName = itemRequiredGamepass(itemId)
                    if passName and not ownsGamepass(passName) then
                        autoPickupLast[itemId] = math.huge
                    else
                        autoPickupLast[itemId] = os.clock() + 0.35
                        local c, h, root = getMyCharacter()
                        local f = findMapItem(itemId)
                        if c and h and root and f then
                            local dist = (f.part.Position - root.Position).Magnitude
                            if dist <= PICKUP_RANGE or isPlayerIdle(c, root, h) then
                                local callOk, got, reason = pcall(pickupItemSilently, itemId)
                                if not callOk then
                                    G.__PLSafeLastError = "pickup: " .. tostring(got)
                                end
                                if hasItem(itemId) then
                                    autoPickupFailCount[itemId] = 0
                                    autoPickupLast[itemId] = 0
                                else
                                    local fails = (autoPickupFailCount[itemId] or 0) + 1
                                    autoPickupFailCount[itemId] = fails
                                    if fails >= 3 then
                                        autoPickupLast[itemId] = math.huge
                                    else
                                        local base = (itemId == "Soda" and fails == 1) and 0.6 or 2.5
                                        autoPickupLast[itemId] = os.clock() + base * fails
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end)
        pickupBusy = false
        if not okAll then
            G.__PLSafeLastError = "pickup: " .. tostring(errAll)
        end
    end)
end

LocalPlayer.CharacterAdded:Connect(function()
    autoPickupAccum = 0
    autoPickupLast = {}
    autoPickupFailCount = {}
    if currentPickupSession then
        pcall(endSilentPickupSession, currentPickupSession)
    end
end)

local Window = Rayfield:CreateWindow({
    Name = "Nexus Hub",
    LoadingTitle = "Nexus Hub",
    LoadingSubtitle = "Prison Life • Rayfield",
    Theme = "Default",
    Icon = 0,
    ToggleUIKeybind = "RightShift",
    ShowText = "Menu",
    DisableRayfieldPrompts = true,
    ConfigurationSaving = {
        Enabled = true,
        FolderName = "NexusHub",
        FileName = "PrisonLife",
    },
    Discord = {
        Enabled = false,
        Invite = "",
        RememberJoins = false,
    },
    KeySystem = false,
})

local aimTab = Window:CreateTab(L("tab_aim"))
local espTab = Window:CreateTab(L("tab_esp"))
local itemsTab = Window:CreateTab(L("tab_items"))
local infoTab = Window:CreateTab(L("tab_safety"))

local aimStatusLabel = nil

aimTab:CreateSection(L("sec_silent"))
aimTab:CreateParagraph({
    Title = L("p_how_t"),
    Content = L("p_how_c"),
})

local aimToggle
aimToggle = aimTab:CreateToggle({
    Name = L("tog_aim"),
    CurrentValue = true,
    Flag = "AimEnabled",
    Callback = function(value)
        State.Aimbot = value
    end,
})

aimTab:CreateSlider({
    Name = L("sl_miss"),
    Range = { 0, 100 },
    Increment = 5,
    Suffix = "%",
    CurrentValue = 0,
    Flag = "AimMissChance",
    Callback = function(value)
        State.MissChance = value
    end,
})

aimTab:CreateParagraph({
    Title = L("p_miss_t"),
    Content = L("p_miss_c"),
})

aimTab:CreateParagraph({
    Title = L("p_miss_exc_t"),
    Content = L("p_miss_exc_c"),
})

local missAddDropdown = nil
local missSelectDropdown = nil
local missChanceSlider = nil
local missListLabel = nil
local missRefreshing = false

local function updateMissExceptionLabel()
    if not missListLabel then
        return
    end
    local parts = {}
    for _, def in ipairs(MISS_WEAPON_DEFS) do
        local chance = State.WeaponMiss[def.id]
        if chance ~= nil then
            table.insert(parts, L(def.key) .. " — " .. tostring(math.floor(chance + 0.5)) .. "%")
        end
    end
    local text
    if #parts == 0 then
        text = L("lbl_miss_list") .. ": " .. L("lbl_miss_none")
    else
        text = L("lbl_miss_list") .. ": " .. table.concat(parts, " | ")
    end
    pcall(function()
        missListLabel:Set(text)
    end)
end

local function getMissExceptionIds()
    local ids = {}
    for _, def in ipairs(MISS_WEAPON_DEFS) do
        if State.WeaponMiss[def.id] ~= nil then
            table.insert(ids, def.id)
        end
    end
    return ids
end

local function refreshMissSelect(selectWeapon)
    local ids = getMissExceptionIds()
    local options = {}
    for _, id in ipairs(ids) do
        local def = getMissWeaponDef(id)
        if def then
            table.insert(options, L(def.key))
        end
    end
    if #options == 0 then
        options = { L("opt_miss_none") }
    end
    if missSelectDropdown and missSelectDropdown.Refresh then
        pcall(function()
            missSelectDropdown:Refresh(options)
        end)
    end

    local selectedId = nil
    if selectWeapon and State.WeaponMiss[selectWeapon] ~= nil then
        selectedId = selectWeapon
    elseif #ids > 0 then
        selectedId = ids[1]
    end

    missRefreshing = true
    if selectedId then
        State.MissWeapon = selectedId
        local def = getMissWeaponDef(selectedId)
        if missSelectDropdown and missSelectDropdown.Set and def then
            pcall(function()
                missSelectDropdown:Set({ L(def.key) })
            end)
        end
        if missChanceSlider and missChanceSlider.Set then
            pcall(function()
                missChanceSlider:Set(State.WeaponMiss[selectedId])
            end)
        end
    else
        State.MissWeapon = nil
        if missSelectDropdown and missSelectDropdown.Set then
            pcall(function()
                missSelectDropdown:Set({ L("opt_miss_none") })
            end)
        end
        if missChanceSlider and missChanceSlider.Set then
            pcall(function()
                missChanceSlider:Set(0)
            end)
        end
    end
    missRefreshing = false
    refreshEquippedCache(State)
    updateMissExceptionLabel()
end

local missAddOptions = { L("opt_miss_add") }
for _, def in ipairs(MISS_WEAPON_DEFS) do
    table.insert(missAddOptions, L(def.key))
end

missAddDropdown = aimTab:CreateDropdown({
    Name = L("dd_miss_add"),
    Options = missAddOptions,
    CurrentOption = { L("opt_miss_add") },
    Callback = function(option)
        if missRefreshing then
            return
        end
        local value = type(option) == "table" and option[1] or option
        if not value or optionMatches(value, "opt_miss_add") then
            return
        end
        local def = findMissWeaponByLabel(value)
        if not def then
            return
        end
        if State.WeaponMiss[def.id] == nil then
            State.WeaponMiss[def.id] = 0
            saveWeaponMiss()
        end
        refreshMissSelect(def.id)
        missRefreshing = true
        pcall(function()
            missAddDropdown:Set({ L("opt_miss_add") })
        end)
        missRefreshing = false
    end,
})

missSelectDropdown = aimTab:CreateDropdown({
    Name = L("dd_miss_weapon"),
    Options = { L("opt_miss_none") },
    CurrentOption = { L("opt_miss_none") },
    Callback = function(option)
        if missRefreshing then
            return
        end
        local value = type(option) == "table" and option[1] or option
        if not value or optionMatches(value, "opt_miss_none") then
            State.MissWeapon = nil
            return
        end
        local def = findMissWeaponByLabel(value)
        if def and State.WeaponMiss[def.id] ~= nil then
            State.MissWeapon = def.id
            missRefreshing = true
            if missChanceSlider and missChanceSlider.Set then
                pcall(function()
                    missChanceSlider:Set(State.WeaponMiss[def.id])
                end)
            end
            missRefreshing = false
            refreshEquippedCache(State)
        end
    end,
})

missChanceSlider = aimTab:CreateSlider({
    Name = L("sl_weapon_miss"),
    Range = { 0, 100 },
    Increment = 5,
    Suffix = "%",
    CurrentValue = 0,
    Callback = function(value)
        if missRefreshing then
            return
        end
        if State.MissWeapon and State.WeaponMiss[State.MissWeapon] ~= nil then
            State.WeaponMiss[State.MissWeapon] = value
            saveWeaponMiss()
            refreshEquippedCache(State)
            updateMissExceptionLabel()
        end
    end,
})

local function removeMissException()
    local weapon = State.MissWeapon
    if weapon and State.WeaponMiss[weapon] ~= nil then
        State.WeaponMiss[weapon] = nil
        saveWeaponMiss()
        refreshMissSelect(nil)
    end
end

local missRemoveButton = nil
missRemoveButton = aimTab:CreateButton({
    Name = L("btn_miss_remove"),
    Callback = removeMissException,
})

missListLabel = aimTab:CreateLabel(L("lbl_miss_list") .. ": " .. L("lbl_miss_none"))

do
    local firstId = nil
    for _, def in ipairs(MISS_WEAPON_DEFS) do
        if State.WeaponMiss[def.id] ~= nil then
            firstId = def.id
            break
        end
    end
    refreshMissSelect(firstId)
end

aimTab:CreateSlider({
    Name = L("sl_dist"),
    Range = { 50, 5000 },
    Increment = 50,
    Suffix = "studs",
    CurrentValue = 5000,
    Flag = "AimMaxDistance",
    Callback = function(value)
        State.MaxDistance = value
    end,
})

aimTab:CreateDropdown({
    Name = L("dd_target"),
    Options = { L("opt_nearest"), L("opt_crosshair") },
    CurrentOption = { L(IS_MOBILE and "opt_crosshair" or "opt_nearest") },
    Flag = "AimTargetMode",
    Callback = function(option)
        local value = type(option) == "table" and option[1] or option
        State.TargetMode = optionMatches(value, "opt_crosshair") and "crosshair" or "nearest"
    end,
})

aimTab:CreateToggle({
    Name = L("tog_visible"),
    CurrentValue = false,
    Flag = "AimVisibleOnly",
    Callback = function(value)
        State.VisibleOnly = value
    end,
})

aimTab:CreateDropdown({
    Name = L("dd_part"),
    Options = { L("opt_body"), L("opt_head"), L("opt_random") },
    CurrentOption = { L("opt_body") },
    Flag = "AimHitPart",
    Callback = function(option)
        local value = type(option) == "table" and option[1] or option
        if optionMatches(value, "opt_head") then
            State.HitPart = "Head"
        elseif optionMatches(value, "opt_random") then
            State.HitPart = "Random"
        else
            State.HitPart = "Body"
        end
    end,
})

aimStatusLabel = aimTab:CreateLabel(L("lbl_target"))

aimTab:CreateButton({
    Name = L("btn_check"),
    Callback = function()
        local target = findNearestEnemy()
        if target then
            Rayfield:Notify({
                Title = L("nf_t"),
                Content = L("nf_c", target.player.Name, math.floor(target.distance + 0.5), State.HitPart),
                Duration = 5,
                Image = 4483362458,
            })
        else
            Rayfield:Notify({
                Title = L("nn_t"),
                Content = L("nn_c"),
                Duration = 5,
                Image = 4483362458,
            })
        end
    end,
})

espTab:CreateSection(L("sec_esp"))
espTab:CreateParagraph({
    Title = L("p_esp_t"),
    Content = L("p_esp_c"),
})

espTab:CreateToggle({
    Name = L("tog_esp"),
    CurrentValue = true,
    Flag = "EspEnabled",
    Callback = function(value)
        State.ESP = value
    end,
})

espTab:CreateToggle({
    Name = L("tog_names"),
    CurrentValue = true,
    Flag = "EspTags",
    Callback = function(value)
        State.ESPTags = value
    end,
})

espTab:CreateToggle({
    Name = L("tog_health"),
    CurrentValue = true,
    Flag = "EspHealth",
    Callback = function(value)
        State.ESPHealth = value
    end,
})

espTab:CreateToggle({
    Name = L("tog_walls"),
    CurrentValue = true,
    Flag = "EspWalls",
    Callback = function(value)
        State.ESPWalls = value
    end,
})

espTab:CreateToggle({
    Name = L("tog_allies"),
    CurrentValue = true,
    Flag = "EspAllies",
    Callback = function(value)
        State.ESPAllies = value
    end,
})

espTab:CreateSlider({
    Name = L("sl_espdist"),
    Range = { 50, 1500 },
    Increment = 50,
    Suffix = "studs",
    CurrentValue = 1000,
    Flag = "EspDistance",
    Callback = function(value)
        State.ESPDistance = value
    end,
})

local itemOptions = {}
for _, def in ipairs(ITEM_DEFS) do
    table.insert(itemOptions, L(def.key))
end

itemsTab:CreateSection(L("sec_items"))
itemsTab:CreateParagraph({
    Title = L("p_items_t"),
    Content = L("p_items_c"),
})

itemsTab:CreateDropdown({
    Name = L("dd_item"),
    Options = itemOptions,
    CurrentOption = { L("it_mp5") },
    Flag = "ItemSelect",
    Callback = function(option)
        local value = type(option) == "table" and option[1] or option
        local def = findItemDefByLabel(value)
        if def then
            State.SelectedItem = def.id
        end
    end,
})

itemsTab:CreateButton({
    Name = L("btn_take"),
    Callback = function()
        task.spawn(function()
            takeSelectedItem(true)
        end)
    end,
})

itemsTab:CreateSection(L("sec_auto"))

itemsTab:CreateToggle({
    Name = L("tog_auto_sel"),
    CurrentValue = false,
    Flag = "ItemAutoSelected",
    Callback = function(value)
        State.AutoSelected = value
    end,
})

itemsTab:CreateToggle({
    Name = L("tog_auto_weapons"),
    CurrentValue = false,
    Flag = "ItemAutoWeapons",
    Callback = function(value)
        State.AutoWeapons = value
    end,
})

itemsTab:CreateToggle({
    Name = L("tog_auto_melee"),
    CurrentValue = false,
    Flag = "ItemAutoMelee",
    Callback = function(value)
        State.AutoMelee = value
    end,
})

itemsTab:CreateToggle({
    Name = L("tog_auto_keycard"),
    CurrentValue = true,
    Flag = "ItemAutoKeycard",
    Callback = function(value)
        State.AutoKeycard = value
    end,
})

itemsTab:CreateToggle({
    Name = L("tog_auto_shield"),
    CurrentValue = false,
    Flag = "ItemAutoShield",
    Callback = function(value)
        State.AutoShield = value
    end,
})

itemsTab:CreateToggle({
    Name = L("tog_auto_c4"),
    CurrentValue = false,
    Flag = "ItemAutoC4",
    Callback = function(value)
        State.AutoC4 = value
    end,
})

itemsTab:CreateToggle({
    Name = L("tog_auto_food"),
    CurrentValue = false,
    Flag = "ItemAutoFood",
    Callback = function(value)
        State.AutoFood = value
    end,
})

infoTab:CreateParagraph({
    Title = L("p_save_t"),
    Content = L("p_save_c"),
})

infoTab:CreateParagraph({
    Title = L("p_lang_t"),
    Content = L("p_lang_c", LANG_NAMES[CURRENT_LANG] or CURRENT_LANG, CURRENT_LOCALE),
})

infoTab:CreateSection(L("sec_safety"))
infoTab:CreateParagraph({
    Title = L("p_safe_t"),
    Content = L("p_safe_c"),
})

infoTab:CreateParagraph({
    Title = L("p_ban_t"),
    Content = L("p_ban_c"),
})

infoTab:CreateButton({
    Name = L("btn_panic"),
    Callback = function()
        State.Aimbot = false
        if aimToggle and aimToggle.Set then
            pcall(function()
                aimToggle:Set(false)
            end)
        end
        Rayfield:Notify({
            Title = L("np_t"),
            Content = L("np_c"),
            Duration = 4,
            Image = 4483362458,
        })
    end,
})

infoTab:CreateButton({
    Name = L("btn_reset"),
    Callback = function()
        resetStuckGunState()
        Rayfield:Notify({
            Title = L("nr_t"),
            Content = L("nr_c"),
            Duration = 4,
            Image = 4483362458,
        })
    end,
})

local cleanup

infoTab:CreateButton({
    Name = L("btn_close"),
    Callback = function()
        if cleanup then
            task.defer(cleanup)
        end
    end,
})

pcall(function()
    Rayfield:LoadConfiguration()
end)

-- ============================================================
-- Startup
-- ============================================================

local hookOk, hookErr = installAimHook()
if not hookOk then
    warn("[Nexus Hub] Aimbot unavailable: " .. tostring(hookErr))
end

local tracerOk, tracerErr = installTracerHook()
if not tracerOk then
    warn("[Nexus Hub] Visual tracers were not intercepted: " .. tostring(tracerErr))
end

local statusAccum = 0
local espAccum = 0
local targetAccum = 0
local lastStatus = ""

local function updateTargetCache(dt)
    if not State.Aimbot then
        State.Target = nil
        targetAccum = 0
        return
    end

    targetAccum = targetAccum + dt
    if targetAccum < TARGET_INTERVAL then
        return
    end
    targetAccum = 0

    local ok, target = pcall(findNearestEnemy)
    if ok then
        State.Target = target
    else
        State.Target = nil
    end
end

local function updateStatus(dt)
    statusAccum = statusAccum + dt
    if statusAccum < STATUS_INTERVAL then
        return
    end
    statusAccum = 0

    if not aimStatusLabel then
        return
    end

    local text
    if not State.Aimbot then
        text = L("st_off")
    else
        local target = State.Target
        if target then
            text = L("st_fmt", target.player.Name, math.floor(target.distance + 0.5), State.HitPart)
        else
            text = L("st_none")
        end
    end

    if text ~= lastStatus then
        lastStatus = text
        pcall(function()
            aimStatusLabel:Set(text)
        end)
    end
end

espConn = RunService.Heartbeat:Connect(function(dt)
    local ok, err = pcall(function()
        checkPickupWatchdog()
        refreshEquippedCache(State)
        updateTargetCache(dt)
        updateStatus(dt)
        updateAutoPickup(dt)
        espAccum = espAccum + dt
        if espAccum >= ESP_INTERVAL then
            espAccum = 0
            updateESP()
        end
    end)
    if not ok then
        G.__PLSafeLastError = "loop: " .. tostring(err)
        warn("[Nexus Hub] loop: " .. tostring(err))
    end
end)

cleanup = function()
    State.Aimbot = false
    State.Target = nil
    State.PendingShot = nil
    State.ESP = false
    clearESP()
    if espConn then
        espConn:Disconnect()
        espConn = nil
    end
    if G.__PLSafeTracersHooked then
        local hooked = G.__PLSafeTracersHooked
        if hooked.Module then
            for name, original in pairs(hooked.Originals or {}) do
                hooked.Module[name] = original
            end
        end
        G.__PLSafeTracersHooked = nil
    end
    if G.__PLSafeAimHook2 then
        G.__PLSafeAimHook2.State = State
    end
    if G.__PLSafeCleanup == cleanup then
        G.__PLSafeCleanup = nil
    end
    if G.__PLSafeRayfield == Rayfield then
        G.__PLSafeRayfield = nil
    end
    pcall(function()
        Rayfield:Destroy()
    end)
end

G.__PLSafeRayfield = Rayfield
G.__PLSafeCleanup = cleanup

if hookOk then
    Rayfield:Notify({
        Title = L("n_loaded_t"),
        Content = tracerOk and L("n_loaded_c1") or L("n_loaded_c2"),
        Duration = 8,
        Image = 4483362458,
    })
else
    local reason = tostring(hookErr)
    Rayfield:Notify({
        Title = L("n_unavail_t"),
        Content = reason == "ShootEvent not found in this game" and L("n_unavail_c1") or L("n_unavail_c2"),
        Duration = 8,
        Image = 4483362458,
    })
end
