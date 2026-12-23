-- Рекурсивный поиск элемента по имени внутри окна Rate Calculator
local function find_elem(parent, target_name)
  if not (parent and parent.valid) then return nil end
  if parent.name == target_name then return parent end
  for _, child in pairs(parent.children) do
    local found = find_elem(child, target_name)
    if found then return found end
  end
  return nil
end

-- Извлечение строкового числа из локализованной подписи Rate Calculator
local function extract_rate_text(caption)
  if type(caption) == "string" then
    return caption
  elseif type(caption) == "table" then
    -- Структура в gui-rates.lua: {"gui.rcalc-colored-caption", {"", rate_caption, suffix}, color}
    if caption[1] == "gui.rcalc-colored-caption" and type(caption[2]) == "table" then
      return tostring(caption[2][2] or "")
    end
  end
  return ""
end

-- Парсинг таблицы входящих ингредиентов
local function get_ingredients_rich_text(player)
  local rcalc_win = player.gui.screen.rcalc_window
  if not (rcalc_win and rcalc_win.valid) then return nil end

  local rates_flow = find_elem(rcalc_win, "rates_flow")
  if not (rates_flow and #rates_flow.children > 0) then return nil end

  -- Проверяем первую колонку в rates_flow: является ли она блоком "ingredients"
  local first_col = rates_flow.children[1]
  local header = first_col.children[1]
  if not (header and type(header.caption) == "table" and header.caption[1] == "gui.rcalc-ingredients") then
    return "Входящих ингредиентов нет."
  end

  local rates_table = first_col.children[2]
  if not rates_table then return "Таблица пуста." end

  local lines = {}
  for _, row in pairs(rates_table.children) do
    -- Пропускаем служебные фиктивные ресурсы (электричество, загрязнение, тепло)
    if not string.find(row.name, "rcalc%-.*%-dummy") then
      local icon_elem = row.icon
      local tag = ""

      if icon_elem then
        if icon_elem.type == "choose-elem-button" and icon_elem.elem_value then
          local val = icon_elem.elem_value
          if val.quality and val.quality ~= "normal" then
            tag = "[item=" .. val.name .. ",quality=" .. val.quality .. "]"
          else
            tag = "[item=" .. val.name .. "]"
          end
        elseif icon_elem.type == "sprite-button" and icon_elem.sprite then
          local fluid_name = string.match(icon_elem.sprite, "fluid/(.*)")
          if fluid_name then
            tag = "[fluid=" .. fluid_name .. "]"
          end
        end
      end

      -- Последний элемент в строке — label со скоростью (rcalc_rate_label)
      local rate_label = row.children[#row.children]
      local rate_str = rate_label and extract_rate_text(rate_label.caption) or ""

      if tag ~= "" then
        -- Формат строки: [item=iron-plate] 45
        table.insert(lines, tag .. " " .. rate_str)
      end
    end
  end

  if #lines == 0 then
    return "Входящих ингредиентов нет."
  end

  return table.concat(lines, "\n")
end

-- Создание или обновление окна с текстом для копирования (Ctrl+C)
local function show_copy_window(player, text)
  if player.gui.screen.rcalc_bp_copy_window then
    player.gui.screen.rcalc_bp_copy_window.destroy()
  end

  local frame = player.gui.screen.add({
    type = "frame",
    name = "rcalc_bp_copy_window",
    direction = "vertical",
    caption = "Скопируйте для чертежа (Ctrl + C)"
  })
  frame.auto_center = true

  local textbox = frame.add({
    type = "text-box",
    name = "rcalc_bp_copy_textbox",
    text = text
  })
  textbox.style.width = 320
  textbox.style.height = 160
  textbox.focus()
  textbox.select_all()

  local close_btn = frame.add({
    type = "button",
    name = "rcalc_bp_copy_close",
    caption = "Закрыть"
  })
  close_btn.style.horizontally_stretchable = true
end

-- Подключаем кнопку в заголовок окна Rate Calculator при его открытии
script.on_event(defines.events.on_gui_opened, function(event)
  local player = game.get_player(event.player_index)
  if not player then return end

  local rcalc_win = player.gui.screen.rcalc_window
  if rcalc_win and rcalc_win.valid and rcalc_win.visible then
    local titlebar = rcalc_win.children[1]
    if titlebar and not titlebar.rcalc_bp_copy_btn then
      -- Добавляем кнопку в шапку окна перед кнопкой закрытия
      local btn = titlebar.add({
        type = "sprite-button",
        name = "rcalc_bp_copy_btn",
        style = "frame_action_button",
        sprite = "utility/copy",
        tooltip = "Скопировать входящие ингредиенты (Rich Text)"
      })
      titlebar.swap_children(#titlebar.children - 1, #titlebar.children)
    end
  end
end)

-- Обработка нажатий на кнопки нашего аддона
script.on_event(defines.events.on_gui_click, function(event)
  local elem = event.element
  if not (elem and elem.valid) then return end
  local player = game.get_player(event.player_index)
  if not player then return end

  if elem.name == "rcalc_bp_copy_btn" then
    local result_text = get_ingredients_rich_text(player)
    if result_text then
      show_copy_window(player, result_text)
    end
  elseif elem.name == "rcalc_bp_copy_close" then
    if player.gui.screen.rcalc_bp_copy_window then
      player.gui.screen.rcalc_bp_copy_window.destroy()
    end
  end
end)
