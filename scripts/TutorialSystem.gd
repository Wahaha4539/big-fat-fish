extends Node

class_name TutorialSystem

var tutorial_steps: Array = [
    {
        "trigger": "level_1_start",
        "message": "欢迎来到《大肥鱼守饭锅》！\n守住电饭锅，别让饿坏了的敌人抢走。",
        "highlight": "bowls"
    },
    {
        "trigger": "first_rice",
        "message": "米是你的货币，用来建塔和放技能。",
        "highlight": "rice"
    },
    {
        "trigger": "first_tower",
        "message": "先点一个塔按钮，再点一块可建造的地砖放下它。",
        "highlight": "tower_buttons"
    },
    {
        "trigger": "first_wave",
        "message": "敌人会一波波自动来。点「下一波」可以提前开波，拿奖励米。",
        "highlight": "next_wave_button"
    },
    {
        "trigger": "low_rice",
        "message": "米很少时（<20），塔的攻速 +10%！",
        "highlight": "rice"
    },
    {
        "trigger": "first_leftovers",
        "message": "没花完的米会变成剩饭。剩饭放过 3 波会变质，生出霉菌团。",
        "highlight": "leftovers"
    },
    {
        "trigger": "mirror_tile",
        "message": "镜面地砖会让 20% 的射击打中假身。用台灯鱼照出真敌人。",
        "highlight": "special_tiles"
    },
    {
        "trigger": "first_boss",
        "message": "Boss 战！每个 Boss 都有独特机制，仔细看它们的能力。",
        "highlight": "boss"
    }
]

var completed_steps: Dictionary = {}

func check_tutorial(trigger: String, context: Dictionary = {}):
    for step in tutorial_steps:
        if step.trigger == trigger and not completed_steps.get(trigger, false):
            show_tutorial(step, context)
            completed_steps[trigger] = true
            return true
    return false

func show_tutorial(step: Dictionary, context: Dictionary):
    # Show tutorial message
    GameEventBus.emit_show_message(step.message, 5.0)
    
    # Highlight relevant UI element
    match step.highlight:
        "bowls":
            # Highlight bowls display
            pass
        "rice":
            # Highlight rice display
            pass
        "tower_buttons":
            # Highlight tower buttons
            pass
        "next_wave_button":
            # Highlight next wave button
            pass
        "leftovers":
            # Highlight leftovers display
            pass
        "special_tiles":
            # Highlight special tiles on map
            pass
        "boss":
            # Highlight boss
            pass
    
    # Play tutorial sound
    AudioManager.play_sound("ability_use")

func reset_tutorials():
    completed_steps.clear()
