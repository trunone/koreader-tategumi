describe("zh_boshiamy_keyboard and generic_ime", function()
    local IME
    local boshiamy_keyboard
    local old_reader_settings

    setup(function()
        require("commonrequire")
        old_reader_settings = G_reader_settings
        G_reader_settings = {
            readSetting = function(self, key, default)
                if key == "keyboard_chinese_boshiamy_settings" then
                    return { show_candi = true }
                end
                return default
            end,
            saveSetting = function() end,
        }
        IME = require("ui/data/keyboardlayouts/generic_ime")
        boshiamy_keyboard = dofile("frontend/ui/data/keyboardlayouts/zh_boshiamy_keyboard.lua")
    end)

    teardown(function()
        G_reader_settings = old_reader_settings
    end)

    local function make_inputbox()
        local text_content = ""
        local inputbox = {
            addChars = function(self, str)
                text_content = text_content .. str
            end,
            delChar = function(self)
                local util = require("util")
                local chars = util.splitToChars(text_content)
                if #chars > 0 then
                    table.remove(chars, #chars)
                    text_content = table.concat(chars)
                end
            end,
            delToStartOfLine = function() text_content = "" end,
            clear = function() text_content = "" end,
            upLine = function() end,
            downLine = function() end,
            leftChar = function() end,
            rightChar = function() end,
            unfocus = function() end,
            onCloseKeyboard = function() end,
            onTapTextBox = function() end,
            onHoldTextBox = function() end,
            onSwipeTextBox = function() end,
        }
        return inputbox, function() return text_content end
    end

    local function new_wrapped_inputbox()
        local inputbox, get_text = make_inputbox()
        boshiamy_keyboard.wrapInputBox(inputbox)
        -- Clear any stack left over from a previous test
        inputbox:onCloseKeyboard()
        return inputbox, get_text
    end

    local function press(inputbox, str)
        for _, char in ipairs(require("util").splitToChars(str)) do
            inputbox:addChars(char)
        end
    end

    it("should expose the shared stack through getStack() in generic_ime", function()
        local ime = IME:new{ code_map = { a = "對" } }
        local stack = ime:getStack()
        assert.is_not_nil(stack)
        assert.is_equal("", stack[#stack].code)
    end)

    it("should have letter keys on layers 1 and 2 as plain strings", function()
        -- Row 2, Key 1 ("Q")
        assert.is_equal("Q", boshiamy_keyboard.keys[2][1][1])
        assert.is_equal("Q", boshiamy_keyboard.keys[2][1][2])
        -- Row 3, Key 1 ("A")
        assert.is_equal("A", boshiamy_keyboard.keys[3][1][1])
        assert.is_equal("A", boshiamy_keyboard.keys[3][1][2])
        -- Row 4, Key 2 ("Z")
        assert.is_equal("Z", boshiamy_keyboard.keys[4][2][1])
        assert.is_equal("Z", boshiamy_keyboard.keys[4][2][2])
    end)

    it("should handle input and display composition roots and commit on separator", function()
        local inputbox, get_text = new_wrapped_inputbox()

        press(inputbox, "A")
        assert.is_equal("對 (A)", get_text())

        press(inputbox, " ")
        assert.is_equal("對", get_text())

        -- Lowercase physical-keyboard input maps to the same code
        press(inputbox, "q")
        assert.is_equal("對高 (Q)", get_text())
        press(inputbox, " ")
        assert.is_equal("對高", get_text())
    end)

    it("should cycle candidates with the switch keys", function()
        local inputbox, get_text = new_wrapped_inputbox()

        press(inputbox, "''")
        assert.is_equal("“ ('')[〝]", get_text())

        press(inputbox, "→")
        assert.is_equal("〝 ('')[“]", get_text())

        press(inputbox, "←")
        assert.is_equal("“ ('')[〝]", get_text())

        press(inputbox, " ")
        assert.is_equal("“", get_text())
    end)

    it("should keep earlier pending characters when a new stack entry starts", function()
        local inputbox, get_text = new_wrapped_inputbox()

        press(inputbox, "ab")
        assert.is_truthy(get_text():find("鎮 (AB)", 1, true))

        -- "abq" is not a code, so "q" starts a second stack entry
        press(inputbox, "q")
        local text = get_text()
        assert.is_truthy(text:find("鎮", 1, true))
        assert.is_truthy(text:find("高 (Q)", 1, true))

        press(inputbox, " ")
        assert.is_equal("鎮高", get_text())
    end)

    it("should shorten the composition code on backspace", function()
        local inputbox, get_text = new_wrapped_inputbox()

        press(inputbox, "ab")
        assert.is_equal("鎮 (AB)", get_text())

        inputbox:delChar()
        assert.is_equal("對 (A)", get_text())

        inputbox:delChar()
        assert.is_equal("", get_text())
    end)

    it("should commit pending composition when switching keyboard layout", function()
        local inputbox, get_text = new_wrapped_inputbox()

        press(inputbox, "a")
        assert.is_equal("對 (A)", get_text())

        assert.is_not_nil(inputbox.onSwitchingKeyboardLayout)
        inputbox:onSwitchingKeyboardLayout()
        assert.is_equal("對", get_text())
    end)

    it("should hide the candidate list when disabled in layout settings", function()
        local inputbox, get_text = new_wrapped_inputbox()
        local menu_items = boshiamy_keyboard:genMenuItems()

        menu_items[1].callback() -- show_candi = false
        press(inputbox, "''")
        assert.is_equal("“ ('')", get_text())
        press(inputbox, " ")
        assert.is_equal("“", get_text())

        menu_items[1].callback() -- show_candi = true
        press(inputbox, "''")
        assert.is_equal("““ ('')[〝]", get_text())
        press(inputbox, " ")
        assert.is_equal("““", get_text())
    end)
end)
