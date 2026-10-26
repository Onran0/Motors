-- Copyright (C) 2026 Onran
-- SPDX-License-Identifier: GPL-3.0-only

UTILS = {}

function UTILS.pos_to_num(pos)
    local x, y, z = pos[1], pos[2], pos[3]
    local ux = bit.band(x, 0xFFF)
    local uz = bit.band(z, 0xFFF)

    return bit.bor(
            bit.lshift(ux, 20),
            bit.lshift(y, 12),
            uz
    )
end

function UTILS.num_to_pos(n)
    local uz = bit.band(n, 0xFFF)
    local y  = bit.band(bit.rshift(n, 12), 0xFF)
    local ux = bit.band(bit.rshift(n, 20), 0xFFF)

    local x  = ux >= 2048 and (ux - 4096) or ux
    local z  = uz >= 2048 and (uz - 4096) or uz

    return { x, y, z }
end

local function mat4_mul(matrices)
    local result = mat4.idt()

    for _, matrix in ipairs(matrices) do
        result = mat4.mul(result, matrix)
    end

    return result
end

function UTILS.euler_to_mat4(vector)
    local matrices = {}
    for pos, axis in ipairs(vector) do
        local vec = { 0, 0, 0 }

        if axis ~= 0 then
            vec[pos] = 1
            table.insert(matrices, mat4.rotate(vec, axis))
        end
    end

    return mat4_mul(matrices)
end

function UTILS.table_checksum(data)
    local hash = 5381
    local MAX_32 = 4294967296
    local uint24_mask = 16777216

    local function mix(val)
        hash = ((hash * 33) + val) % MAX_32
    end

    local function process(item)
        local t = type(item)

        if t == "number" then
            mix(1)
            local floor, frac = math.modf(item)
            mix(math.abs(floor) % MAX_32)
            mix(math.floor(math.abs(frac) * 1000000))
        elseif t == "string" then
            mix(2)
            for i = 1, #item do
                mix(string.byte(item, i))
            end
        elseif t == "boolean" then
            mix(3)
            mix(item and 1 or 0)
        elseif t == "table" then
            mix(4)
            local keys = {}
            for k in pairs(item) do
                local kt = type(k)
                if kt == "string" or kt == "number" or kt == "boolean" then
                    table.insert(keys, k)
                end
            end

            table.sort(keys, function(a, b)
                if type(a) ~= type(b) then
                    return type(a) < type(b)
                end
                return a < b
            end)

            for _, k in ipairs(keys) do
                process(k)
                process(item[k])
            end
        end
    end

    process(data)

    return hash % uint24_mask
end

function UTILS.vec3_chunk(vec)
    local x = math.floor(vec[1] / CHUNK_SIZE)
    local z = math.floor(vec[3] / CHUNK_SIZE)
    return x, z
end

function UTILS.vec3_min(a, b)
    return {
        math.min(a[1], b[1]),
        math.min(a[2], b[2]),
        math.min(a[3], b[3])
    }
end

function UTILS.vec3_max(a, b)
    return {
        math.max(a[1], b[1]),
        math.max(a[2], b[2]),
        math.max(a[3], b[3])
    }
end

function UTILS.vec3_zero()
    return { 0, 0, 0 }
end

UTILS.temp_vec3 = UTILS.vec3_zero()

UTILS.temp_vecs3 = {
    UTILS.vec3_zero(),
    UTILS.vec3_zero(),
    UTILS.vec3_zero(),
    UTILS.vec3_zero()
}

function UTILS.is_inside_area(x, y, z, min, max)
    return (
            x >= min[1] and y >= min[2] and z >= min[3]
    ) and (
            x <= max[1] and y <= max[2] and z <= max[3]
    )
end

function UTILS.get_occupied_cells(id, rotation_index)
    local min_pos, size = unpack(block.get_hitbox(id, rotation_index))
    local x0, y0, z0 = math.floor(min_pos[1]), math.floor(min_pos[2]), math.floor(min_pos[3])
    local x1 = math.ceil(min_pos[1] + size[1]) - 1
    local y1 = math.ceil(min_pos[2] + size[2]) - 1
    local z1 = math.ceil(min_pos[3] + size[3]) - 1

    local cells = {}
    for x = x0, x1 do
        for y = y0, y1 do
            for z = z0, z1 do
                cells[#cells + 1] = { x, y, z }
            end
        end
    end
    return cells
end

function UTILS.lerp(a, b, t)
    return a + (b - a) * t
end

function UTILS.lerp_angle(a, b, t)
    return UTILS.lerp(
            UTILS.angle_to_180_format(a),
            UTILS.angle_to_180_format(b),
            t
    ) % 360
end

function UTILS.angles_diff(a, b)
    return (b - a + 180) % 360 - 180
end

function UTILS.angles_dist(a, b)
    return math.abs(UTILS.angles_diff(a, b))
end

function UTILS.angle_to_180_format(angle)
    return (angle + 180) % 360 - 180
end

function UTILS.rpm_to_degrees_per_sec(rpm)
    return rpm / 60 * 360
end

function UTILS.clamp_angle(angle, min, max)
    local inside

    if min <= max then
        inside = angle >= min and angle <= max
    else
        inside = angle >= min or angle <= max
    end

    if inside then
        return angle
    end

    local dist_min = math.abs(UTILS.angle_to_180_format(angle - min))
    local dist_max = math.abs(UTILS.angle_to_180_format(angle - max))

    return dist_min <= dist_max and min or max
end

function UTILS.eulers_delta(new, old)
    return {
        -UTILS.angles_diff(new[1], old[1]),
        -UTILS.angles_diff(new[2], old[2]),
        -UTILS.angles_diff(new[3], old[3])
    }
end

local execute_on_render = { }

function UTILS.execute_on_render(func, counter)
    table.insert(execute_on_render, {
        counter = counter or 1,
        func = func
    })
end

function UTILS.execute_deferred_to_on_render_actions()
    for i = 1, #execute_on_render do
        local data = execute_on_render[i]

        data.counter = data.counter - 1

        if data.counter <= 0 then
            local status, err = pcall(data.func)

            if not status then
                print("failed to execute deferred to on render action: " .. err)
            end

            execute_on_render[i] = nil
        end
    end
end