"""Offline addon integration and SavedVariables upgrade checks under Lua 5.1."""
from pathlib import Path
import sys

from lupa.lua51 import LuaRuntime

qa = Path(__file__).resolve().parent
src = qa.parent / "ForeverGlimmer"
toc = (src / "ForeverGlimmer.toc").read_text(encoding="utf-8-sig").splitlines()
modules = sys.argv[1:] or [line.strip() for line in toc if line.strip().endswith(".lua")]


def load_addon(setup=None):
    runtime = LuaRuntime(unpack_returned_tuples=True)
    runtime.execute((qa / "wow.lua").read_text(encoding="utf-8"), name="@mock")
    runtime.execute("NS={}")
    if setup:
        runtime.execute(setup)
    loader = runtime.eval("function(bytes,name) return assert(loadstring(bytes,name)) end")
    for module in modules:
        source = (src / module).read_text(encoding="utf-8-sig")
        loader(source, "@" + module)("ForeverGlimmer", runtime.globals().NS)
    return runtime


runtime = load_addon()
runtime.execute((qa / "checks.lua").read_text(encoding="utf-8"), name="@checks")
checks = runtime.globals().qaPassed
if "Detection.lua" in modules:
    numeric = load_addon("""
        local files={crosshair_mine_32=901, crosshair_gatherherbs_32=902,
                     cursor_gatherherbs_32=903, cursor_interact_32=903,
                     cursor_mail_32=904, crosshair_mail_32=903}
        C_Texture.GetAtlasInfo=function(atlas)
            local id=files[string.lower(atlas)]
            if id then return {file=id} end
        end
        SetUnitCursorTexture=function(texture)
            texture:SetTexture(QA.cursorFile)
            return true
        end
    """)
    numeric.execute('QA.target({kind="object"})')
    for atlas_id, expected in [(901,"ore"), (902,"herb"), (903,"interact"), (904,"mail")]:
        numeric.globals().QA.cursorFile = atlas_id
        assert numeric.globals().NS.Detect()[0] == expected, f"cursor texture {atlas_id}"
        checks += 1
if "Main.lua" in modules:
    for original, expected in [(26, 56), (16, 16), (32, 32), (40, 40)]:
        upgrade = load_addon()
        upgrade.execute("ForeverGlimmerDB={enabled=false,opacity=65,categories={ore=false}}")
        db = upgrade.globals().ForeverGlimmerDB
        db.size = original
        upgrade.execute('QA.fire("ADDON_LOADED","ForeverGlimmer"); QA.fire("PLAYER_LOGIN")')
        assert db.size == expected, f"Upgrade from size {original} produced {db.size}, expected {expected}"
        assert db.enabled is False and db.opacity == 65 and db.categories.ore is False
        checks += 1
        if original == 26:
            upgrade.execute('QA.command("size 26"); QA.fire("PLAYER_LOGOUT")')
            reload = load_addon()
            reloaded_db = reload.eval("{enabled=false,opacity=65,size=26}")
            for key, value in db.items():
                if isinstance(value, (str, float, int, bool)):
                    reloaded_db[key] = value
            reload.globals().ForeverGlimmerDB = reloaded_db
            reload.execute('QA.fire("ADDON_LOADED","ForeverGlimmer"); QA.fire("PLAYER_LOGIN")')
            assert reloaded_db.size == 26, "Manually chosen size 26 changed again on second login"
            checks += 1
    saved = load_addon()
    saved.execute('ForeverGlimmerDB={sizeRevision=2,size=56,categorySizes={loot=30,herb=68}}')
    saved.execute('QA.fire("ADDON_LOADED","ForeverGlimmer"); QA.fire("PLAYER_LOGIN")')
    for key, expected in [("loot", 30), ("herb", 68), ("ore", 56)]:
        assert saved.globals().NS.GetIconSize(key) == expected, key
    checks += 1
    if "Options.lua" in modules:
        fallback = load_addon()
        fallback.execute('Settings=nil; QA.fire("ADDON_LOADED","ForeverGlimmer"); QA.fire("PLAYER_LOGIN")')
        fallback.execute('QA.command(""); assert(ForeverGlimmerSizeSlider:IsVisible())')
        checks += 1
    if "Minimap.lua" in modules:
        for angle in (0, 90, 180, 270):
            session = load_addon(f"ForeverGlimmerDB={{minimapAngle={angle}}}")
            session.execute('QA.fire("ADDON_LOADED","ForeverGlimmer"); QA.fire("PLAYER_LOGIN")')
            x,y = session.eval("function() local _,_,_,x,y=ForeverGlimmerMinimapButton:GetPoint(1); return x,y end")()
            assert (angle==0 and x>50 and abs(y)<1 or angle==90 and y>50 and abs(x)<1 or
                    angle==180 and x< -50 and abs(y)<1 or angle==270 and y< -50 and abs(x)<1), angle
            checks += 1
        broken = load_addon('ForeverGlimmerDB={minimapAngle="old-save"}')
        broken.execute('QA.fire("ADDON_LOADED","ForeverGlimmer"); QA.fire("PLAYER_LOGIN")')
        assert 0 <= broken.globals().ForeverGlimmerDB.minimapAngle < 360
        checks += 1
    if "NativeIcon.lua" in modules:
        login = 'QA.fire("ADDON_LOADED","ForeverGlimmer"); QA.fire("PLAYER_LOGIN")'
        upgraded = load_addon('ForeverGlimmerDB={hideNativeIcons={interact=true}}')
        upgraded.execute(login)
        assert upgraded.globals().NS.ShouldHideNativeIcon("mail") is True
        upgraded.globals().NS.SetHideNativeIcon("mail", False)
        assert upgraded.globals().NS.ShouldHideNativeIcon("interact") is True
        checks += 1
        saved_mail = load_addon('ForeverGlimmerDB={categories={mail=false},hideNativeIcons={interact=true,mail=false}}')
        saved_mail.execute(login)
        assert saved_mail.globals().NS.ShouldHideNativeIcon("mail") is False
        assert saved_mail.globals().ForeverGlimmerDB.categories.mail is False
        checks += 1
        previous = load_addon("""
            ForeverGlimmerDB={sizeRevision=2,size=61,categoryHeights={herb=-52},categorySizes={loot=72}}
        """)
        previous.execute(login)
        previous.execute("""
            NS.OpenSizePanel()
            assert(ForeverGlimmerHideAllNativeButton:IsVisible() and ForeverGlimmerSizeSlider:GetValue()==61)
            assert(NS.GetNativeIconSummary()=="Mixed")
            for _,category in ipairs(NS.categories) do
                assert(NS.ShouldHideNativeIcon(category.key)==(category.key=="herb"))
            end
            assert(NS.GetIconHeight("herb")==-52 and NS.GetIconSize("loot")==72)
        """)
        checks += 1
        for hide, state in [(True, "On"), (False, "Off")]:
            previous.globals().NS.SetAllHideNativeIcons(hide)
            previous.execute('QA.fire("PLAYER_LOGOUT")')
            persisted = previous.globals().ForeverGlimmerDB
            reload = load_addon()
            db = reload.table_from({
                "size": persisted.size, "sizeRevision": persisted.sizeRevision,
                "categoryHeights": dict(persisted.categoryHeights.items()),
                "categorySizes": dict(persisted.categorySizes.items()),
                "hideNativeIcons": dict(persisted.hideNativeIcons.items()),
            }, recursive=True)
            reload.globals().ForeverGlimmerDB = db
            reload.execute(login)
            reload.execute('NS.OpenSizePanel(); assert(ForeverGlimmerSizeSlider:GetValue()==61)')
            assert reload.globals().NS.GetNativeIconSummary() == state
            assert reload.globals().NS.GetIconHeight("herb") == -52 and reload.globals().NS.GetIconSize("loot") == 72
            checks += 1
            previous = reload
        restored = load_addon("""
            ForeverGlimmerDB={categoryHeights={ore=43,herb=-85,loot=-430},hideNativeIcons={herb=false,ore=true}}
        """)
        restored.execute(login)
        restored.execute("""
            assert(NS.GetIconHeight("ore")==43 and NS.GetIconHeight("herb")==-85)
            assert(NS.GetIconHeight("loot")==-120 and NS.GetIconHeight("quest")==0)
            assert(not NS.ShouldHideNativeIcon("herb") and NS.ShouldHideNativeIcon("ore"))
            assert(not NS.ShouldHideNativeIcon("treasure"))
        """)
        checks += 1
        for current, expected in [("0","1.8"), ("0.75","0.75")]:
            interrupted = load_addon('ForeverGlimmerDB={nativeWorldtextOriginal="1.8"}')
            interrupted.globals().QA.cv.softtargetworldtextsize = current
            interrupted.execute(login)
            assert interrupted.globals().QA.cv.softtargetworldtextsize == expected
            assert interrupted.globals().ForeverGlimmerDB.nativeWorldtextOriginal is None
            checks += 1
        locked = load_addon("""
            ForeverGlimmerDB={nativeWorldtextOriginal="1.4"}
            QA.cv.softtargetworldtextsize="0"; QA.setCombat(true)
        """)
        locked.execute(login)
        locked.execute("""
            assert(QA.cv.softtargetworldtextsize=="0")
            assert(ForeverGlimmerDB.nativeWorldtextOriginal=="1.4")
            QA.setCombat(false); QA.fire("PLAYER_REGEN_ENABLED")
            assert(QA.cv.softtargetworldtextsize=="1.4" and ForeverGlimmerDB.nativeWorldtextOriginal==nil)
        """)
        checks += 1
        for treatment in ["QA.cv.softtargetworldtextsize=nil",
                          "QA.readOnly.softtargetworldtextsize=true"]:
            limited = load_addon(treatment)
            limited.execute(login)
            limited.execute("""
                local p=QA.target({kind="object",id=1617})
                local n=p.UnitFrame.SoftTargetFrame.Icon
                QA.fire("PLAYER_SOFT_INTERACT_CHANGED"); assert(n:GetAlpha()==0)
                QA.target(nil); QA.fire("PLAYER_SOFT_INTERACT_CHANGED"); assert(n:GetAlpha()==1)
                assert(ForeverGlimmerDB.nativeWorldtextOriginal==nil)
            """)
            checks += 1


def suite(name, journal=False):
    setup = (qa / "quest_mock.lua").read_text(encoding="utf-8") if journal else None
    return load_addon(setup).execute((qa / f"{name}.lua").read_text(encoding="utf-8"), name="@" + name)


if "Sounds.lua" in modules and "Main.lua" in modules:
    checks += suite("sound_checks")
    for volume, treasure in ((0, None), (30, False), (60, True), (100, "false")):
        restored = load_addon("ForeverGlimmerDB={sounds={herb=false,ore=true}}")
        restored.globals().ForeverGlimmerDB.soundVolume = volume
        restored.globals().ForeverGlimmerDB.sounds.treasure = treasure
        restored.execute('QA.fire("ADDON_LOADED","ForeverGlimmer"); QA.fire("PLAYER_LOGIN"); QA.command("")')
        assert restored.eval("ForeverGlimmerVolumeSlider:GetValue()") == volume
        assert restored.eval("not NS.db.sounds.herb and NS.db.sounds.ore")
        assert restored.eval("NS.db.sounds.treasure") is (treasure is True)
        checks += 1

if "Interaction.lua" in modules and "Main.lua" in modules:
    checks += suite("interaction_plate_checks")
    checks += suite("setting_safety_checks")
    checks += suite("marker_refresh_checks")
    checks += suite("mail_checks")
if "QuestPlates.lua" in modules and "QuestKills.lua" in modules:
    checks += suite("quest_checks", journal=True)
    checks += suite("quest_refresh_checks", journal=True)
if "QuestObjects.lua" in modules:
    checks += suite("object_checks", journal=True)
    checks += suite("quest_item_checks", journal=True)
if "Treasures.lua" in modules:
    passed, ids, names, excluded = suite("treasure_checks")
    print(f"Treasure checks covered {ids} IDs, {names} English names and {excluded} exclusions")
    checks += passed
    localized = load_addon('GetLocale=function() return "deDE" end')
    localized.execute("""
        QA.target({kind="object", id=74447, name="Große eisenbeschlagene Truhe"})
        assert(NS.Detect() == "treasure")
        QA.target({kind="object", id=9999999, name="Large Iron Bound Chest"})
        assert(NS.Detect() == "interact")
    """)
    checks += 2
print(f"Lua 5.1 {checks} checks passed")
