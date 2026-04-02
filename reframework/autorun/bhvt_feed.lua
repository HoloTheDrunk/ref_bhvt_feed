---@class Node
---@field id integer
---@field name string

---@class (exact) NodeStack
---@field private array Node[]
---@field private start integer The current initial index
---@field private count integer The current amount of occupied slots
---@field private length integer The maximum length of the array
---@field new fun(length: integer): self
---@field push fun(self: self, id: number, name: string): nil
---@field to_array fun(self: self): Node[]
---@field __index fun(self: self, index: integer): Node?
---@field __len fun(self: self): integer
local NodeStack = {}

function NodeStack.new(length)
  return setmetatable({
    array = {},
    start = 0,
    count = 0,
    length = length,
  }, NodeStack)
end

---Adds `value` to the end of the circular array, replacing the first element if
---max capacity has been reached.
function NodeStack:push(id, name)
  if self.count > 0 and self.array[(self.start - 1) % self.count].id == id then
    return
  end
  self.array[(self.start + self.count) % self.length] = { id = id, name = name }
  if self.count < self.length then
    self.count = self.count + 1
  else
    self.start = (self.start + 1) % self.length
  end
end

function NodeStack:__len()
  return self.count
end

function NodeStack:__index(index)
  if type(index) ~= 'number' then
    return rawget(NodeStack, index)
  end

  if index <= 0 or index > self.length then return end
  index = index - 1
  return self.array[(self.start + index) % self.length]
end

---Returns a new instance of a regular Lua array, filled with the values from
---this circular array in the ipairs iteration order (the "expected" order).
function NodeStack:to_array()
  local arr = {}
  for _, v in ipairs(self) do
    arr[#arr + 1] = v
  end
  return arr
end

local node_stack = NodeStack.new(10)

---@type REManagedObject | nil
local player = nil
---@type BehaviorTree | nil
local player_bhvt = nil

local function init_bhvt()
  if not player then return end
  local obj = player:call("get_GameObject")
  player_bhvt = obj:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
end

sdk.hook(
  sdk.find_type_definition("snow.player.PlayerQuestBase")
  :get_method("start") --[[@as REMethodDefinition]],
  function(args)
    if args[2] then
      player = sdk.to_managed_object(args[2])
    end
    init_bhvt()
  end)

sdk.hook(
  sdk.find_type_definition("snow.player.PlayerQuestBase")
  :get_method("update") --[[@as REMethodDefinition]],
  function(args)
    if not player then
      player = sdk.to_managed_object(args[2])
    end
    if not player_bhvt then
      init_bhvt()
      return
    end
    local id = player_bhvt:call("getCurrentNodeID(System.UInt32)", nil)
    local name = player_bhvt:call("getCurrentNodeName(System.UInt32)", nil)
    node_stack:push(id, name)
  end)

re.on_draw_ui(function()
  if imgui.tree_node("BHVT Feed") then
    if not player_bhvt then
      imgui.text("player_bhvt not initialized")
    else
      imgui.begin_rect()
      for i = #node_stack, 1, -1 do
        local node = node_stack[i]
        imgui.text(string.format("%d : %s", node.id, node.name))
      end
      imgui.end_rect(0, 0)
    end
    imgui.tree_pop()
  end
end)
