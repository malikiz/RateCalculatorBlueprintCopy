-- Рекурсивный поиск элемента по имени
local function find_elem(parent, target_name)
  if not (parent and parent.valid) then return nil end
  if parent.name == target_name then return parent end
  for _, child in pairs(parent.children) do
    local found = find_elem(child, target_name)
    if found then return found end
  end
  return nil
end

-- Добавление кнопки в заголовок окна Rate Calculator
local function ensure_copy_button(player)
  if not (player and player.valid) then return end
  local rcalc_win = player.gui.screen.rcalc_window
  if rcalc_win and rcalc_win.valid then
    local titlebar = rcalc_win.children[1]
    if titlebar then
      if titlebar.rcalc_bp_copy_btn then
        titlebar.rcalc_bp_copy_btn.destroy()
      end
      local btn = titlebar.add({
        type = "sprite-button",
        name = "rcalc_bp_copy_btn",
        style = "tool_button",
        sprite = "utility/copy",
        tooltip = "Скопировать входящие ингредиенты (Rich Text)"
      })
      btn.style.size = { 24, 24 }
      btn.style.padding = 2

      titlebar.swap_children(#titlebar.children - 1, #titlebar.children)
    end
  end
end


-- Извлечение числа из подписи Rate Calculator
local function extract_rate_text(caption)
  if type(caption) == "string" then
    return caption
  elseif type(caption) == "table" then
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

  local first_col = rates_flow.children[1]
  local header = first_col.children[1]
  if not (header and type(header.caption) == "table" and header.caption[1] == "gui.rcalc-ingredients") then
    return "Входящих ингредиентов нет."
  end

  local rates_table = first_col.children[2]
  if not rates_table then return "Таблица пуста." end

  local lines = {}
  for _, row in pairs(rates_table.children) do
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

      local rate_label = row.children[#row.children]
      local rate_str = rate_label and extract_rate_text(rate_label.caption) or ""

      if tag ~= "" then
        table.insert(lines, tag .. " " .. rate_str)
      end
    end
  end

  if #lines == 0 then
    return "Входящих ингредиентов нет."
  end

  return table.concat(lines, "\n")
end

-- Закрытие нашего окна с возвратом очереди фокуса окну Rate Calculator
local function close_copy_window(player)
  local win = player.gui.screen.rcalc_bp_copy_window
  local should_restore_rcalc = false

  if win and win.valid then
    should_restore_rcalc = win.tags and win.tags.restore_rcalc or false
    win.destroy()
  end

  -- Возвращаем окно Rate Calculator в player.opened, чтобы следующее нажатие Esc закрыло уже его
  local rcalc_win = player.gui.screen.rcalc_window
  if should_restore_rcalc and rcalc_win and rcalc_win.valid and rcalc_win.visible then
    player.opened = rcalc_win
  end
end

-- Окно для копирования (Ctrl+C)
local function show_copy_window(player, text)
  local rcalc_win = player.gui.screen.rcalc_window
  local was_rcalc_opened = (player.opened == rcalc_win)

  -- Удаляем старое окно, если было открыто
  local old_win = player.gui.screen.rcalc_bp_copy_window
  if old_win and old_win.valid then
    was_rcalc_opened = was_rcalc_opened or (old_win.tags and old_win.tags.restore_rcalc) or false
    old_win.destroy()
  end

  -- Проверяем в следующую миллисекунду/тик: если Rate Calculator успел скрыться при смене player.opened, возвращаем ему видимость
  local frame = player.gui.screen.add({
    type = "frame",
    name = "rcalc_bp_copy_window",
    direction = "vertical",
    tags = { restore_rcalc = was_rcalc_opened }
  })
  frame.auto_center = true

  -- Кастомная шапка (Titlebar)
  local titlebar = frame.add({
    type = "flow",
    direction = "horizontal"
  })
  titlebar.drag_target = frame

  local title = titlebar.add({
    type = "label",
    style = "frame_title",
    caption = "Скопируйте для чертежа (Ctrl + C)",
    ignored_by_interaction = true
  })

  local filler = titlebar.add({
    type = "empty-widget",
    style = "draggable_space_header",
    ignored_by_interaction = true
  })
  filler.style.horizontally_stretchable = true
  filler.style.height = 24
  filler.style.right_margin = 4

  titlebar.add({
    type = "sprite-button",
    name = "rcalc_bp_copy_close",
    style = "frame_action_button",
    sprite = "utility/close",
    tooltip = { "gui.close-instruction" }
  })

  local textbox = frame.add({
    type = "text-box",
    name = "rcalc_bp_copy_textbox",
    text = text
  })
  textbox.style.width = 340
  textbox.style.height = 160
  textbox.focus()
  textbox.select_all()

  -- Переключаем фокус на наше окно
  player.opened = frame

  -- Принудительно оставляем окно Rate Calculator видимым на экране
  if rcalc_win and rcalc_win.valid then
    rcalc_win.visible = true
  end

  frame.bring_to_front()
end

-- Отслеживаем выделение рамкой Rate Calculator
local function on_area_selected(event)
  if event.item == "rcalc-selection-tool" then
    local player_index = event.player_index
    script.on_nth_tick(1, function()
      script.on_nth_tick(1, nil)
      local player = game.get_player(player_index)
      if player then
        ensure_copy_button(player)
      end
    end)
  end
end

script.on_event(defines.events.on_player_selected_area, on_area_selected)
script.on_event(defines.events.on_player_alt_selected_area, on_area_selected)

-- Резервная проверка при открытии окна через горячую клавишу или закрепление
script.on_event(defines.events.on_gui_opened, function(event)
  local player = game.get_player(event.player_index)
  if player then
    ensure_copy_button(player)
  end
end)

-- Закрытие окна по нажатию Esc или E
script.on_event(defines.events.on_gui_closed, function(event)
  if event.element and event.element.valid and event.element.name == "rcalc_bp_copy_window" then
    local player = game.get_player(event.player_index)
    if player then
      close_copy_window(player)
    end
  end
end)

-- Обработка кликов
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
    close_copy_window(player)
  end
end)
