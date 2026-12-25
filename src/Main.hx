package mods.death_screen_optimized_layout;

import haxe.Timer;
import mods.api.Context;
import mods.api.Mod;
import openfl.display.DisplayObject;
import openfl.display.DisplayObjectContainer;
import openfl.display.InteractiveObject;
import openfl.events.Event;

/**
 * A smaller knocked-out screen. The game's own pieces are found as it adds them to its scene layers
 * (public `sceneGraphManager.getLayer`), by their instance names: the revive panel on the pop-up layer
 * (`revive_prompt` in Ultimate Rampage, with `current_reward`; `DR_revive_prompt` with its king
 * elsewhere), the spacebar tab next to it, and the "Continue?" countdown among the dungeon screens. Only
 * what is added to a layer or to its holder is looked at; the clips' own animations deeper down are
 * skipped at once. Display only: every button stays the game's own, so nothing the game sends changes.
 * Reading the game's scene is why the mod is `extends`.
 */
class Main extends Mod {
	/** Scene layers: dungeon screens (the countdown) and pop-ups (the revive panel, the spacebar tab). */
	static inline var SCREENS_LAYER = 50;

	static inline var POPUP_LAYER = 105;

	/**
	 * The game slides the tab in to this x, writing its place on each frame, half a second when all goes
	 * well: looked at every TAB_MS until it is there, TAB_TRIES times at most.
	 */
	static inline var TAB_X = 20;

	static inline var TAB_MS = 100;

	static inline var TAB_TRIES = 100;

	static inline var TAB_KEY = 9;

	static inline var ENTER_KEY = 13;

	var ctx:Context;

	var screens:Null<DisplayObject>;

	var popups:Null<DisplayObject>;

	/** The revive panel on screen and its layout, held only while it is. */
	var panel:Null<DisplayObjectContainer>;

	var layout:Null<Layout>;

	var soon:Null<Timer>;

	var later:Null<Timer>;

	/** The king on screen, held only while he is. */
	var king:Null<DisplayObject>;

	/** This mod made him transparent (another mod may too: only what we did is undone). */
	var kingHidden:Bool = false;

	override public function init(ctx:Context):Void {
		this.ctx = ctx;
		// Hidden bar or box is for one floor: each new floor shows both, so a revive is never missed.
		ctx.onFloorEnter(function(_) Layout.showAll());
		// The mod's one setting. Keys are listed in CONTROLS (the api's rule): while knocked out, it hides
		// both the bar and the panel, or shows them again.
		ctx.keys.action("hideMenus", "Press Key to Hide Menus", "Choose a key to hide or unhide both top and right menus", 72)
			.onPress(function() {
				if (layout != null)
					layout.toggleBoth();
			});
		ctx.onKeyDown(function(code:UInt) {
			if (layout == null)
				return false;
			return code == TAB_KEY ? layout.nextArrow() : code == ENTER_KEY && layout.sparesBomb();
		});
	}

	override public function ready(ctx:Context):Void {
		var game = ctx.core.facade;
		screens = game.sceneGraphManager.getLayer(SCREENS_LAYER);
		popups = game.sceneGraphManager.getLayer(POPUP_LAYER);
		if (popups == null) {
			ctx.log("pop-up layer not found: the knocked-out screen stays as it is");
			return;
		}
		popups.addEventListener(Event.ADDED, onAdded);
	}

	override public function dispose():Void {
		if (popups != null)
			popups.removeEventListener(Event.ADDED, onAdded);
		if (kingHidden)
			setKing(false);
		dropKing(null);
		if (panel != null)
			panel.removeEventListener(Event.REMOVED_FROM_STAGE, panelGone);
		unarrange();
		panel = null;
		screens = popups = null;
	}

	function onAdded(event:Event):Void {
		var added:DisplayObject = cast event.target;
		var parent = added.parent;
		// Only what is added to the layer or to its holder; anything deeper is a clip animating.
		if (parent != popups && (parent == null || parent.parent != popups))
			return;
		var box = Std.downcast(added, DisplayObjectContainer);
		if (box == null)
			return;
		var found = box.getChildByName("revive_king");
		if (found != null) {
			dropKing(null);
			king = found;
			found.addEventListener(Event.REMOVED_FROM_STAGE, dropKing);
			setKing(true);
			ctx.log("hid the king");
		}
		// The spacebar tab, added right after the panel: unseen until it has slid in and is placed.
		if (layout != null && box.getChildByName("tab") != null && box.getChildByName("label") != null)
			layout.conceal(box);
		// The Use button tells a revive panel from the "Really exit dungeon?" pop-up, which lists the reward too.
		if (box.getChildByName("prompt_button_1_buy_me") != null && box != panel) {
			panelGone(null);
			panel = box;
			box.addEventListener(Event.REMOVED_FROM_STAGE, panelGone);
			arrange(box);
		}
	}

	/**
	 * Lays the screen out once the game has filled the panel, then the tab once it has slid in; both stay
	 * transparent until then, so only our layout shows. The countdown is placed as soon as its screen
	 * comes (the game only shows and hides it, never moves it).
	 */
	function arrange(box:DisplayObjectContainer):Void {
		unarrange();
		layout = new Layout(ctx.core.facade, popups);
		layout.onToggle = function(what) ctx.log(what);
		layout.conceal(box);
		if (screens != null)
			screens.addEventListener(Event.ADDED, onScreenAdded);
		soon = Timer.delay(function() {
			soon = null;
			if (layout == null || box.stage == null)
				return;
			try {
				layout.revivePanel(box);
				placeCountdown();
				ctx.log("compact screen on (view " + Std.int(layout.viewW) + " x " + Std.int(layout.viewH) + ")");
			} catch (e:Dynamic) {
				ctx.log("compact screen failed: " + e);
			}
			// Whatever happened, the revive buttons must be seen.
			layout.reveal(box);
		}, 0);
		waitForTab(TAB_TRIES);
	}

	/** The tab is placed once its slide is over: before, the slide would take it away from the bar again. */
	function waitForTab(tries:Int):Void {
		later = Timer.delay(function() {
			later = null;
			if (layout == null || panel == null || panel.stage == null)
				return;
			var tab = Layout.spacebarTab(popups);
			if (tries > 1 && (tab == null || tab.x < TAB_X - 0.5)) {
				waitForTab(tries - 1);
				return;
			}
			if (tab != null)
				layout.tab(tab);
			// The countdown's screen, and the game's menu, may have come after the panel.
			placeCountdown();
			layout.link();
		}, TAB_MS);
	}

	function placeCountdown():Void {
		if (screens != null && layout != null)
			layout.countdown(Layout.find(screens, "scrn_defeat_countdown", 3), Layout.find(screens, "scrn_defeat_start_text", 3));
	}

	/** The dungeon screens (with the countdown) added while knocked out: only the layer's and its holder's. */
	function onScreenAdded(event:Event):Void {
		var parent = (cast event.target : DisplayObject).parent;
		if (parent == screens || (parent != null && parent.parent == screens))
			placeCountdown();
	}

	/** Everything back as the game had it (the countdown stays the game's for the whole floor). */
	function unarrange():Void {
		stopTimers();
		if (screens != null)
			screens.removeEventListener(Event.ADDED, onScreenAdded);
		if (layout != null) {
			layout.restore();
			ctx.log("compact screen off");
		}
		layout = null;
	}

	/**
	 * Revived, or the dungeon is lost: then the game takes the panel away and leaves its tab for the last
	 * seconds. It is of no more use, and it would be back at the left: hidden until the game drops it too.
	 */
	function panelGone(_):Void {
		if (panel != null)
			panel.removeEventListener(Event.REMOVED_FROM_STAGE, panelGone);
		var tab = Layout.spacebarTab(popups);
		unarrange();
		panel = null;
		if (tab != null)
			tab.visible = false;
	}

	function stopTimers():Void {
		if (soon != null)
			soon.stop();
		if (later != null)
			later.stop();
		soon = later = null;
	}

	/** Transparent and click-through, or back: the game keeps playing him as usual. */
	function setKing(hide:Bool):Void {
		kingHidden = hide;
		if (king == null)
			return;
		king.alpha = hide ? 0 : 1;
		var clip = Std.downcast(king, InteractiveObject);
		if (clip != null)
			clip.mouseEnabled = !hide;
		var box = Std.downcast(king, DisplayObjectContainer);
		if (box != null)
			box.mouseChildren = !hide;
	}

	function dropKing(_):Void {
		if (king != null)
			king.removeEventListener(Event.REMOVED_FROM_STAGE, dropKing);
		king = null;
		kingHidden = false;
	}
}
