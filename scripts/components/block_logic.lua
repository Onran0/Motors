-- Copyright (C) 2026 Onran
-- SPDX-License-Identifier: GPL-3.0-only

local Contraption = require "classes/Contraption"

local tsf = entity.transform
local body = entity.rigidbody

local block_id = ARGS.id
local block_local_pos = ARGS.local_pos

local unit_id = ARGS.unit_id
local contr_id = ARGS.contr_id

local block_states = ARGS.states

if SAVED_DATA.block then
    block_id = SAVED_DATA.block.id
    block_local_pos = SAVED_DATA.block.local_pos
    block_states = SAVED_DATA.block.states

    unit_id = SAVED_DATA.unit_id
    contr_id = SAVED_DATA.contr_id
end

local rot_profile = block.get_rotation_profile(block_id)

function on_save()
    SAVED_DATA = {
        block = {
            id = block_id,
            local_pos = block_local_pos,
            states = block_states
        },
        unit_id = unit_id,
        contr_id = contr_id,
    }
end

do -- setup physics
    body:set_gravity_scale(0)
    body:set_mass(math.huge)
    body:set_body_type("kinematic")
end

function get_states()
    return block_states
end

function set_states(states)
    block_states = states
end

function get_id()
    return block_id
end

function get_contr_id()
    return contr_id
end

function get_unit_id()
    return unit_id
end

local ent_bind_points = { }

for i = 1, PHYS_BLOCK_ENTITY_BIND_POINTS_COUNT do
    ent_bind_points[i] = UTILS.vec3_zero()
end

function get_entity_bind_points()
    return ent_bind_points
end

local function calculate_entity_bind_points(world_pos, world_rot)
    local size = body:get_size()

    local dest1, dest2 = UTILS.temp_vecs3[1], UTILS.temp_vecs3[2]

    for i = 1, PHYS_BLOCK_ENTITY_BIND_POINTS_COUNT do
        vec3.mul(PHYS_BLOCK_ENTITY_BIND_POINTS[i], size, dest1)
        mat4.mul(world_rot, dest1, dest2)
        vec3.add(world_pos, dest2, ent_bind_points[i])
    end
end

function update_transform()
    local contr = Contraption.get(contr_id)

    if not contr.loaded then
        if not contr:wakeup() then
            return
        end
    end

    local rot = bit.band(block_states, 7)
    local min_pos, hitbox = unpack(block.get_hitbox(block_id, rot))
    body:set_size(hitbox)
    local center = vec3.add(min_pos, vec3.div(hitbox, 2))

    local local_offset = vec3.add(block_local_pos, center)
    local local_rot = ROTATION_MATRICES[rot_profile][rot]

    local world_pos, world_rot = contr:get_world_pos_and_rot(local_offset, local_rot)

    calculate_entity_bind_points(world_pos, world_rot)

    tsf:set_pos(world_pos)
    tsf:set_rot(world_rot)
end

function on_physics_update(delta)
    body:set_vel({0,0,0})
    PHYSICS_UPDATE_FREQ = 1.0 / delta
end

update_transform()