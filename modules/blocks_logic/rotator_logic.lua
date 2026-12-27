-- Copyright (C) 2026 Onran
-- SPDX-License-Identifier: GPL-3.0-only

local assembler = require "assembler"

local M = { }

function M.set_settings(x, y, z, settings)
    -- here's min_speed & max_speed is RPM

    block.set_field(x, y, z, "mode", settings.mode)

    block.set_field(x, y, z, "min_speed", settings.min_speed)
    block.set_field(x, y, z, "max_speed", settings.max_speed)

    block.set_field(x, y, z, "min_angle", settings.min_angle)
    block.set_field(x, y, z, "max_angle", settings.max_angle)

    block.set_field(x, y, z, "invert_signal", settings.invert_signal and 1 or 0)
end

function M.on_placed(x, y, z)
    M.set_settings(x, y, z, {
        mode = ROTATOR_MODE_SPEED_CONTROL,

        min_speed = 15,
        max_speed = -15,

        min_angle = -180,
        max_angle = 180,

        invert_signal = false
    })
end

function M.is_assembled(x, y, z)
    return block.get_field(x, y, z, "is_assembled") == 1
end

function M.get_platform_entity(x, y, z)
    local e = entities.get(
            block.get_field(x, y, z, "platform_entity_uid")
    )

    if e then
        return e:get_component("motors:rotator_platform")
    end
end

function M.set_assembled(x, y, z, value)
    if M.is_assembled(x, y, z) == value then
        return
    end

    local axis = { block.get_Y(x, y, z) }

    if block.get_field(x, y, z, "is_assembled") == 1 then
        entities.get(
                block.get_field(x, y, z, "platform_entity_uid")
        ):get_component("motors:rotator_platform"):disassemble()
    else
        local targetBlockPos = { x + axis[1], y + axis[2], z + axis[3] }

        local contr = assembler.assemble_contraption(targetBlockPos, targetBlockPos, { x, y, z })

        if not contr then
            return false
        end

        block.set_variant(x, y, z, 1)
        block.set_field(x, y, z, "is_assembled", 1)

        local platformEntity = entities.spawn("motors:rotator_platform",
                { x + 0.5, y + 0.5, z + 0.5 },
                {
                    motors__rotator_platform = {
                        mode = block.get_field(x, y, z, "mode"),

                        min_speed = UTILS.rpm_to_degrees_per_sec(block.get_field(x, y, z, "min_speed")),
                        max_speed = UTILS.rpm_to_degrees_per_sec(block.get_field(x, y, z, "max_speed")),

                        min_angle = block.get_field(x, y, z, "min_angle"),
                        max_angle = block.get_field(x, y, z, "max_angle"),

                        invert_signal = block.get_field(x, y, z, "invert_signal") == 1,

                        contr = contr.id,
                        block_pos = { x, y, z },
                        angle = 0,
                        axis = axis
                    }
                }
        )

        block.set_field(x, y, z, "platform_entity_uid", platformEntity:get_uid())
        block.set_field(x, y, z, "contraption_uid", contr.id)
    end

    return true
end

require("blocks_logic/motors_logic_registry").register_motor_logic(
        "motors:rotator", M
)

return M