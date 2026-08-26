-- Mouse-driven auto-tiling for Omarchy: drop a window on a screen edge and the
-- layout rearranges itself around it.
--
-- Hold SUPER and drag a window with the left mouse button. Where you drop it
-- is what decides where it lands:
--
--     +----------+---------------+----------+
--     | corner   |   top edge    |   corner |   left / right . half the screen
--     +----------+---------------+----------+   bottom edge .. bottom half
--     |   left   |    middle:    |   right  |   top edge ..... maximize
--     |   edge   |  no snapping  |   edge   |   corner ....... quarter screen
--     +----------+---------------+----------+   middle ....... normal Hyprland
--     | corner   |  bottom edge  |   corner |
--     +----------+---------------+----------+
--
-- Dropping on an EDGE puts the window in the tiling layout, so every other
-- window on the workspace retiles into the half that is left over. Nothing
-- ends up hidden underneath.
--
-- Dropping in a CORNER parks the window in a floating quarter on top of the
-- others. A quarter cannot be tiled: the tiling layout always fills the whole
-- screen, so there would be no space to put the other windows in.
--
-- Drop a floating window on any edge to hand it back to the tiling layout.
-- A plain SUPER + click never snaps anything: the mouse has to actually move.
--
-- To remove all of this: delete this file and the require("hypr.snap") line in
-- ~/.config/hypr/hyprland.lua.

local settings = {
  -- How deep an edge hotspot is, as a fraction of the screen (0.05 = 5%).
  edge = 0.05,

  -- How far along an edge still counts as a corner (0.25 = the outer quarter).
  corner = 0.25,

  -- How far the mouse must move before a drag counts as a drag and not a click.
  drag_threshold = 10,

  -- Edges put the window in the tiling layout and let the other windows share
  -- the rest of the screen. Set to false to have edges make floating halves
  -- that sit on top of everything instead.
  tile_edges = true,

  -- Snapping to an edge also pulls other loose (floating) windows on the same
  -- workspace back into the tiling layout, so they fill the rest of the screen
  -- instead of staying where they were. Small pop-ups, dialogs and pinned
  -- windows are left alone.
  retile_others = true,

  -- "maximize" fills the screen but keeps the bar visible and the window
  -- draggable. Use "fullscreen" if you want the bar covered as well (leave
  -- fullscreen with SUPER + F).
  top_edge = "maximize",

  -- Resize any window by dragging its edge with a plain left click. Omarchy
  -- ships this off; it is on here because it is the other half of driving the
  -- layout with the mouse. Set to false to go back to the Omarchy default.
  resize_by_dragging_borders = true,

  -- Flash a small label naming the zone every time a window snaps.
  notify = false,
}

-- Mouse-friendly defaults that go with the snapping.
hl.config({
  binds = {
    -- Needed so Hyprland can tell a click from a drag.
    drag_threshold = settings.drag_threshold,
  },
  general = {
    -- Never applies to fullscreen windows, layer surfaces or the lock screen:
    -- Hyprland guards all three.
    resize_on_border = settings.resize_by_dragging_borders,
    extend_border_grab_area = 15,

    -- Free-dragged floating windows snap against screen edges and each other.
    snap = {
      enabled = true,
      respect_gaps = true,
    },
  },
})

---------------------------------------------------------------------------
-- Working out which hotspot the mouse was dropped in
---------------------------------------------------------------------------

-- rel_x / rel_y are 0..1 positions on the monitor the mouse was dropped on.
local function zone_for(rel_x, rel_y)
  local edge, corner = settings.edge, settings.corner
  local left, right = rel_x < edge, rel_x > 1 - edge
  local top, bottom = rel_y < edge, rel_y > 1 - edge
  local near_side = rel_y < corner and "top" or rel_y > 1 - corner and "bottom"
  local near_end = rel_x < corner and "left" or rel_x > 1 - corner and "right"

  if left or right then
    local side = left and "left" or "right"
    if near_side then return near_side .. "-" .. side end
    return side
  end

  if top then
    if near_end then return "top-" .. near_end end
    return "top"
  end

  if bottom then
    if near_end then return "bottom-" .. near_end end
    return "bottom"
  end

  return nil
end

---------------------------------------------------------------------------
-- Measuring the screen
---------------------------------------------------------------------------

-- The part of the monitor windows may use: full size minus whatever the bar
-- and other panels reserved. Monitor size is in pixels, everything else in
-- Hyprland's scaled layout coordinates.
local function usable_area(monitor)
  local scale = monitor.scale or 1
  local reserved = monitor.reserved or {}
  local left, top = reserved.left or 0, reserved.top or 0
  local right, bottom = reserved.right or 0, reserved.bottom or 0

  return {
    x = monitor.x + left,
    y = monitor.y + top,
    w = monitor.width / scale - left - right,
    h = monitor.height / scale - top - bottom,
  }
end

-- Gap settings can be a single number or a per-side table.
local function side_of(key, side, fallback)
  local value = hl.get_config(key)
  if type(value) == "number" then return value end
  if type(value) == "table" and type(value[side]) == "number" then return value[side] end
  return fallback
end

-- One cell of a columns x rows grid, sized exactly the way Hyprland tiles
-- windows itself so snapped windows line up with tiled ones.
local function cell(area, columns, rows, column, row)
  local border = side_of("general.border_size", "top", 2)
  local outer = {
    left = side_of("general.gaps_out", "left", 10),
    right = side_of("general.gaps_out", "right", 10),
    top = side_of("general.gaps_out", "top", 10),
    bottom = side_of("general.gaps_out", "bottom", 10),
  }
  local inner_x = side_of("general.gaps_in", "left", 5)
  local inner_y = side_of("general.gaps_in", "top", 5)

  local full_w = area.w - outer.left - outer.right - 2 * border
  local full_h = area.h - outer.top - outer.bottom - 2 * border
  local step_x = 2 * (inner_x + border)
  local step_y = 2 * (inner_y + border)
  local w = (full_w - (columns - 1) * step_x) / columns
  local h = (full_h - (rows - 1) * step_y) / rows

  return {
    x = math.floor(area.x + outer.left + border + column * (w + step_x)),
    y = math.floor(area.y + outer.top + border + row * (h + step_y)),
    w = math.floor(w),
    h = math.floor(h),
  }
end

local zones = {
  ["left"] =         { label = "Left half",   side = "left",   box = { 2, 1, 0, 0 } },
  ["right"] =        { label = "Right half",  side = "right",  box = { 2, 1, 1, 0 } },
  ["bottom"] =       { label = "Bottom half", side = "bottom", box = { 1, 2, 0, 1 } },
  ["top"] =          { label = "Maximized",   maximize = true, box = { 1, 1, 0, 0 } },
  ["top-left"] =     { label = "Top left quarter",     box = { 2, 2, 0, 0 } },
  ["top-right"] =    { label = "Top right quarter",    box = { 2, 2, 1, 0 } },
  ["bottom-left"] =  { label = "Bottom left quarter",  box = { 2, 2, 0, 1 } },
  ["bottom-right"] = { label = "Bottom right quarter", box = { 2, 2, 1, 1 } },
}

---------------------------------------------------------------------------
-- Snapping into the tiling layout
---------------------------------------------------------------------------

-- A floating window is only "loose" if it looks like a normal window someone
-- moved around. Pop-ups, pickers and dialogs are small, and pinned or
-- fullscreen windows are deliberately where they are: leave those alone.
local function is_loose(window, area)
  if window.pinned or window.fullscreen ~= 0 then return false end
  return window.size.x * window.size.y >= 0.25 * area.w * area.h
end

-- The other windows that can share the workspace with a tiled half: everything
-- already in the layout, plus loose floating windows, which get handed back to
-- the layout so they retile into whatever space is left.
local function companions(window, area)
  local list = {}
  local workspace = window.workspace
  if not workspace then return list end

  for _, other in ipairs(hl.get_windows({ workspace = workspace.id })) do
    if other.address ~= window.address and other.mapped and not other.hidden then
      if not other.floating then
        list[#list + 1] = other
      elseif settings.retile_others and is_loose(other, area) then
        list[#list + 1] = other
      end
    end
  end

  return list
end

-- Tiling a window into a half only works if there is something to fill the
-- other half with, and only in the dwindle layout, whose tree can express
-- "this window on one side, everything else on the other".
local function can_tile(window, area)
  local workspace = window.workspace
  if not workspace or workspace.tiled_layout ~= "dwindle" then return false end
  if window.pinned then return false end
  return #companions(window, area) > 0
end

-- Give the window one half of the workspace and let everything else share the
-- other half. `movetoroot` does the actual work: it lifts the window to the
-- top of the layout tree, which leaves every other window in the sibling half.
local function tile_to_side(window, side, area)
  local target = "address:" .. window.address

  -- Put the loose windows back in the layout first, so that when the dragged
  -- window claims its half there is something to fill the other one.
  for _, other in ipairs(companions(window, area)) do
    if other.floating then
      hl.dispatch(hl.dsp.window.float({ action = "off", window = "address:" .. other.address }))
    end
  end

  if window.floating then
    hl.dispatch(hl.dsp.window.float({ action = "off", window = target }))
  end

  -- Layout messages act on the focused window, so this one has to be focused.
  hl.dispatch(hl.dsp.focus({ window = target }))
  hl.dispatch(hl.dsp.layout("movetoroot"))

  local current = hl.get_window(target)
  if not current then return false end

  -- Left/right want a side-by-side split, top/bottom a stacked one.
  local want_side_by_side = side == "left" or side == "right"
  local is_side_by_side = current.size.x < area.w * 0.75
  if is_side_by_side ~= want_side_by_side then
    hl.dispatch(hl.dsp.layout("togglesplit"))
    current = hl.get_window(target)
    if not current then return false end
  end

  -- movetoroot may have landed it on the wrong side of that split.
  local wrong_side
  if side == "left" then
    wrong_side = current.at.x > area.x + area.w / 2
  elseif side == "right" then
    wrong_side = current.at.x < area.x + area.w / 2
  elseif side == "top" then
    wrong_side = current.at.y > area.y + area.h / 2
  else
    wrong_side = current.at.y < area.y + area.h / 2
  end
  if wrong_side then
    hl.dispatch(hl.dsp.layout("swapsplit"))
  end

  return true
end

---------------------------------------------------------------------------
-- Applying a drop
---------------------------------------------------------------------------

local function announce(label)
  if not settings.notify then return end
  pcall(function()
    hl.notification.create({ text = label, timeout = 700 })
  end)
end

local function apply(window, monitor, zone)
  local action = zones[zone]
  if not action then return end

  -- Every dispatcher below names the window explicitly. By the time this runs
  -- the mouse may be hovering something else, and "the active window" would be
  -- the wrong one.
  local target = "address:" .. window.address
  local area = usable_area(monitor)
  hl.dispatch(hl.dsp.focus({ window = target }))

  if window.fullscreen ~= 0 then
    hl.dispatch(hl.dsp.window.fullscreen_state({ internal = 0, client = -1, window = target }))
  end

  if action.maximize and settings.top_edge == "fullscreen" then
    hl.dispatch(hl.dsp.window.fullscreen_state({ internal = 2, client = -1, window = target }))
    announce("Full screen")
    return
  end

  if action.side and settings.tile_edges and can_tile(window, area) then
    if tile_to_side(window, action.side, area) then
      announce(action.label)
      return
    end
  end

  -- Corners, maximize, and halves with nothing to share the screen with: place
  -- the window as a floating box.
  if not window.floating then
    hl.dispatch(hl.dsp.window.float({ action = "on", window = target }))
  end

  local box = cell(area, table.unpack(action.box))
  -- Size first: resizing keeps the window centred, so the move has to follow.
  hl.dispatch(hl.dsp.window.resize({ x = box.w, y = box.h, window = target }))
  hl.dispatch(hl.dsp.window.move({ x = box.x, y = box.y, window = target }))
  announce(action.label)
end

local function on_drop()
  local window = hl.get_active_window()
  local cursor = hl.get_cursor_pos()
  if not window or not window.mapped or not cursor then return end

  local monitor = hl.get_monitor_at(cursor) or hl.get_monitor_at_cursor()
  if not monitor then return end

  local area = {
    x = monitor.x,
    y = monitor.y,
    w = monitor.width / (monitor.scale or 1),
    h = monitor.height / (monitor.scale or 1),
  }
  local zone = zone_for((cursor.x - area.x) / area.w, (cursor.y - area.y) / area.h)
  if not zone then return end

  -- Let Hyprland finish its own drop handling before moving the window.
  hl.timer(function()
    pcall(apply, window, monitor, zone)
  end, { timeout = 20, type = "oneshot" })
end

-- Fires when SUPER + left mouse button is released after an actual drag.
-- Omarchy's own "Move window" bind on the same button still starts the drag.
hl.bind("SUPER + mouse:272", on_drop, { drag = true, description = "Snap window to dropped-on edge" })

-- Exported so the behaviour can be poked at without a mouse, e.g.
--   hyprctl repl 'return require("hypr.snap").zone_for(0.01, 0.5)'
return {
  zone_for = zone_for,
  cell = cell,
  usable_area = usable_area,
  can_tile = can_tile,
  apply = apply,
  on_drop = on_drop,
}
