package mods.death_screen_optimized_layout;

import brain.uI.UIButton;
import brain.uI.UIObject;
import dBGlobals.DBGlobal;
import facade.DBFacade;
import input.MenuNavigationController;
import openfl.display.BitmapData;
import openfl.display.DisplayObject;
import openfl.display.DisplayObjectContainer;
import openfl.display.Graphics;
import openfl.display.InteractiveObject;
import openfl.display.MovieClip;
import openfl.display.Sprite;
import openfl.filters.BitmapFilter;
import openfl.filters.ColorMatrixFilter;
import openfl.geom.Matrix;
import openfl.geom.Point;
import openfl.geom.Rectangle;
import openfl.text.TextField;
import openfl.text.TextFieldAutoSize;
import openfl.text.TextFormat;
import openfl.text.TextFormatAlign;

/**
 * Moves the game's own knocked-out pieces (in the pop-up layer's units, the view's):
 *
 * - a bar at the top middle, on our own dark frame: the spacebar tab (blue), the "Continue?"
 *   countdown, and Exit to town (red, "EXIT", "TO LEAVE BACK TO TOWN" under it), with a button at its
 *   right that hides and shows it;
 * - the revive panel as a box at the bottom right: KNOCKED OUT with the game's line after it and a
 *   hide button, then Solo and Party (label, the bombs, the owned count, Use or the gem price), and in
 *   Ultimate Rampage the four reward chests side by side, then the coin icon with the total.
 *
 * The two hide buttons are the game's kind of button, in the menu it opens with the panel, above its Use:
 * the mouse, Tab, the arrow keys and a controller all reach them, so the keyboard need not stay on a bomb.
 *
 * Every piece keeps its parent and stays the game's (its buttons work as before). The countdown is the
 * game's for the whole floor, so `restore()` gives everything back when the panel leaves; the panel and
 * the tab go with the game's knock-out, and nothing of them is kept.
 */
class Layout {
	/** The top bar: its frame, then three columns (the tab, the countdown, Exit to town). */
	static inline final BAR_TOP = 6.0;

	static inline final BAR_H = 136.0;

	static inline final BAR_Y = BAR_TOP + BAR_H / 2;

	static inline final PAD = 18.0;

	static inline final GAP = 30.0;

	/** The tab's and Exit's columns: a button, and two lines under it. */
	static inline final COL_W = 134.0;

	static inline final TAB_SCALE = 0.7;

	static inline final BUTTON_H = 38.0;

	static inline final BUTTON_DY = -22.0;

	static inline final CAPTION_DY = 20.0;

	static inline final CAPTION_H = 30.0;

	/** The countdown at a quarter of its size (478 high at the game's scale): about 120. */
	static inline final CLOCK_SCALE = 0.25;

	static inline final CLOCK_W = 133.0;

	static inline final BAR_W = PAD + COL_W + GAP + CLOCK_W + GAP + COL_W + PAD;

	/** A hidden bar is parked this far to the right, off the view (its pieces' looks stay the game's). */
	static inline final PARK = 4000.0;

	/** The box: its margin from the view's right edge, its bottom above the HUD's right column, width. */
	static inline final MARGIN = 15.0;

	static inline final ABOVE_HUD = 220.0;

	/** Ultimate Rampage's box (three bombs a row, the reward); the other dungeons' (one bomb a row). */
	static inline final UR_W = 540.0;

	static inline final OTHER_W = 420.0;

	static inline final HEAD_H = 46.0;

	static inline final ROW_H = 56.0;

	/** Ultimate Rampage's reward: the chests side by side in the left part, the coins in the right. */
	static inline final REWARD_H = 64.0;

	/** The longer side of each chest, as it is seen. */
	static inline final CHEST_SIZE = 44.0;

	static inline final CHEST_PART = 0.6;

	/** From one chest's middle to the next. */
	static inline final CHEST_STEP = 60.0;

	static inline final BUTTON_W = 34.0;

	/** Too faint for any pixel, but not 0, with which nothing under it can be drawn to be measured. */
	static inline final UNSEEN = 0.001;

	/** Red and green swapped (Exit), red and blue swapped (the spacebar); white and black stay. */
	static final TO_RED = [0.0, 1, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0];

	static final TO_BLUE = [0.0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 1, 0];

	/** Your choices, kept for the floor only: a new floor shows both again (see `showAll`). */
	static var barHidden:Bool = false;

	static var boxHidden:Bool = false;

	public static function showAll():Void {
		barHidden = boxHidden = false;
	}

	/** The view's size in the pop-up layer's units (the window's corner, as Hall of Heroes measures it). */
	public var viewW:Float;

	public var viewH:Float;

	/** Called on each hide or show, for the log. */
	public var onToggle:Null<String->Void>;

	/** The game's menu while the panel can be used, and how the names of its two bomb buttons start. */
	static inline final MENU = "REVIVE_MENU";

	static inline final BOMB = "prompt_button_1_";

	var game:DBFacade;

	var menus:MenuNavigationController;

	var layer:DisplayObject;

	var left:Float;

	var top:Float;

	/** With Ultimate Rampage's reward row, or without (the other dungeons have no chests to win). */
	var boxH:Float = HEAD_H + 2 * ROW_H;

	var w:Float = OTHER_W;

	var barLeft:Float;

	/** The panel and the tab kept transparent until laid out, so the game's own layout never shows. */
	var concealed:Array<Moved> = [];

	/** What we moved, hid or retinted, as it was. */
	var moved:Array<Moved> = [];

	var panel:Null<DisplayObjectContainer>;

	var tabClip:Null<DisplayObjectContainer>;

	var clock:Null<DisplayObject>;

	var intro:Null<DisplayObject>;

	var exit:Null<DisplayObjectContainer>;

	/** Ours: the bar's frame (under the countdown), the box, the two buttons, the line under Exit. */
	var bar:Null<Sprite>;

	var back:Null<Sprite>;

	var boxButton:Null<UIButton>;

	var barButton:Null<UIButton>;

	/** The game's Use button our two are linked to, once its menu is open. */
	var use:Null<UIObject>;

	var caption:Null<TextField>;

	/** The box's parts made transparent and click-through while it is hidden, as they were. */
	var tucked:Array<Moved> = [];

	/** Only once the layer is on stage (the panel was just added to it). */
	public function new(game:DBFacade, layer:DisplayObject) {
		this.game = game;
		menus = game.menuNavigationController;
		this.layer = layer;
		var corner = layer.globalToLocal(new Point(layer.stage.stageWidth, layer.stage.stageHeight));
		viewW = corner.x;
		viewH = corner.y;
		barLeft = (viewW - BAR_W) / 2;
	}

	/** Transparent until laid out (the panel is filled, and the tab has slid in, a moment later). */
	public function conceal(obj:DisplayObject):Void {
		for (m in concealed)
			if (m.obj == obj)
				return;
		concealed.push(new Moved(obj));
		obj.alpha = UNSEEN;
	}

	/** Back to the game's own transparency. */
	public function reveal(obj:DisplayObject):Void {
		for (m in concealed)
			if (m.obj == obj) {
				obj.alpha = m.alpha;
				concealed.remove(m);
				return;
			}
	}

	/** Both shown if either is hidden, otherwise both hidden (the key). */
	public function toggleBoth():Void {
		if (panel == null)
			return;
		var hide = !barHidden && !boxHidden;
		if (barHidden != hide)
			setBar(hide);
		hideBox(hide);
		if (onToggle != null)
			onToggle(hide ? "both hidden (key)" : "both shown (key)");
	}

	/** The bar's left edge where it is now: in the view, or parked off it. */
	inline function barX():Float
		return barLeft + (barHidden ? PARK : 0);

	/** The spacebar tab in the bar's first column (once its slide-in is over: the slide writes its place). */
	public function tab(holder:DisplayObjectContainer):Void {
		var button = holder.getChildByName("tab");
		if (button == null || holder.getChildByName("label") == null)
			return;
		if (tabClip == null) {
			tabClip = holder;
			remember(holder);
			holder.scaleX = holder.scaleY = TAB_SCALE;
			// Its slab is made to hang off the view's left edge: our frame replaces it.
			for (i in 0...holder.numChildren)
				if (StringTools.startsWith(holder.getChildAt(i).name, "instance"))
					hide(holder.getChildAt(i));
			tint(button, TO_BLUE);
		}
		centre(holder, holder, barX() + PAD + COL_W / 2, BAR_Y);
		reveal(holder);
	}

	/**
	 * The countdown, and its "Continue?" intro, in the bar's middle, with our frame under them. Set from
	 * the game's numbers (not measured: the clips animate), so placing them again changes nothing.
	 */
	public function countdown(clock:Null<DisplayObject>, intro:Null<DisplayObject>):Void {
		if (clock != null)
			this.clock = clock;
		if (intro != null)
			this.intro = intro;
		var cx = barX() + PAD + COL_W + GAP + CLOCK_W / 2;
		// Each one's middle, from its registration point at the game's scale (1.8).
		if (this.clock != null && this.clock.parent != null) {
			shrink(this.clock, cx - 1.3 * CLOCK_SCALE, BAR_Y - 60.4 * CLOCK_SCALE);
			placeBar();
		}
		if (this.intro != null && this.intro.parent != null)
			shrink(this.intro, cx + 61.3 * CLOCK_SCALE, BAR_Y - 36 * CLOCK_SCALE);
	}

	function shrink(clip:DisplayObject, x:Float, y:Float):Void {
		var m = remember(clip);
		clip.scaleX = m.scaleX * CLOCK_SCALE;
		clip.scaleY = m.scaleY * CLOCK_SCALE;
		var to = clip.parent.globalToLocal(layer.localToGlobal(new Point(x, y)));
		clip.x = to.x;
		clip.y = to.y;
	}

	/** Our frame, under the countdown (and its intro when they share a parent): the pop-ups are above. */
	function placeBar():Void {
		var host = clock.parent;
		if (bar == null) {
			var index = host.getChildIndex(clock);
			if (intro != null && intro.parent == host)
				index = Std.int(Math.min(index, host.getChildIndex(intro)));
			bar = new Sprite();
			bar.mouseEnabled = bar.mouseChildren = false;
			frame(bar.graphics, 0, BAR_W, BAR_H);
			host.addChildAt(bar, index);
		}
		var at = host.globalToLocal(layer.localToGlobal(new Point(barX(), BAR_TOP)));
		var end = host.globalToLocal(layer.localToGlobal(new Point(barX() + BAR_W, BAR_TOP + BAR_H)));
		bar.x = at.x;
		bar.y = at.y;
		bar.scaleX = (end.x - at.x) / BAR_W;
		bar.scaleY = (end.y - at.y) / BAR_H;
	}

	/**
	 * The revive panel as a box, and its Exit to town in the bar. Once per panel. Ultimate Rampage's
	 * (`current_reward`) has three bombs a row for the uses left, the owned count, and the reward; the
	 * other dungeons' has one bomb a row (no limit), the owned count inside the button ("X133"), no chests.
	 */
	public function revivePanel(box:DisplayObjectContainer):Void {
		if (panel != null)
			return;
		panel = box;
		var reward = Std.downcast(box.getChildByName("current_reward"), DisplayObjectContainer);
		if (reward != null) {
			boxH += REWARD_H;
			w = UR_W;
		}
		left = viewW - MARGIN - w;
		top = viewH - ABOVE_HUD - boxH;
		// The other dungeons' bomb icons: unnamed, each right after its row's label.
		var meIcon = iconAfter(box, "label_buy_me"), allIcon = iconAfter(box, "label_buy_all");
		// The game's frame, banners and row shades: our own box replaces them.
		for (i in 0...box.numChildren) {
			var child = box.getChildAt(i);
			if ((StringTools.startsWith(child.name, "instance") && child != meIcon && child != allIcon) || child.name == "dark_row_0")
				hide(child);
		}
		var heading = box.getChildByName("prompt_heading");
		text(heading, 30, 0, left + 14, top + HEAD_H / 2, null);
		// The game's line under the heading, after it in white, as long as there is room.
		if (heading != null) {
			var from = heading.getBounds(layer).right + 12;
			fitWidth(text(box.getChildByName("prompt_text_box"), 20, 0, from, top + HEAD_H / 2, 0xFFFFFF), left + w - BUTTON_W - 22 - from);
		}

		row(box, "buy_me", "hBomb", "quantity_hBomb", meIcon, top + HEAD_H);
		row(box, "buy_all", "pBomb", "quantity_pBomb", allIcon, top + HEAD_H + ROW_H);
		if (reward != null)
			this.reward(reward);

		exit = Std.downcast(box.getChildByName(reward != null ? "prompt_button" : "prompt_button_2"), DisplayObjectContainer);
		if (exit != null)
			makeExit(exit);

		back = new Sprite();
		back.mouseEnabled = back.mouseChildren = false;
		var at = toPanel(left, top), end = toPanel(left + w, top + boxH);
		back.x = at.x;
		back.y = at.y;
		back.scaleX = (end.x - at.x) / w;
		back.scaleY = (end.y - at.y) / boxH;
		box.addChildAt(back, 0);
		boxButton = makeButton(left + w - BUTTON_W - 12, top + 7, onBoxButton);
		barButton = makeButton(barLeft + BAR_W + 8, BAR_TOP + (BAR_H - 32) / 2, onBarButton);
		paint();
		if (boxHidden)
			hideBox(true);
		link();
	}

	/**
	 * One row: its label at the left, the bombs (Ultimate Rampage's three, lit or not; elsewhere the one
	 * icon), the owned count, then Use / the gem price.
	 */
	function row(box:DisplayObjectContainer, name:String, bomb:String, owned:String, icon:Null<DisplayObject>, rowTop:Float):Void {
		var cy = rowTop + ROW_H / 2;
		text(box.getChildByName("label_" + name), 26, 0, left + 14, cy, null);
		if (icon != null)
			fitIn(icon, 38, 0.5, left + 115, cy);
		for (i in 0...3) {
			var cx = left + 125 + i * 36;
			fitIn(box.getChildByName(bomb + "0" + (i + 1)), 34, 0.5, cx, cy);
			fitIn(box.getChildByName(bomb + "0" + (i + 1) + "_off"), 26, 0.5, cx, cy);
		}
		// Sized by its art: elsewhere its count ("X133") sits on top of it, and moves to the count's place.
		var button = Std.downcast(box.getChildByName("prompt_button_1_" + name), DisplayObjectContainer);
		if (button != null)
			fitIn(button, 30, 1, left + w - 12, cy, button.getChildByName("up"));
		var count = box.getChildByName(owned);
		if (count != null) {
			text(count, 20, 0, left + 236, cy, null);
		} else if (button != null) {
			// The other dungeons' "X133": larger, in the narrower box; not clickable there, so a click on
			// the count never uses a bomb.
			count = button.getChildByName("stackable_" + name);
			if (count != null) {
				remember(count);
				setMouse(count, false, false);
				text(count, 28, 0, left + 150, cy, null);
			}
		}
	}

	/** The other dungeons' bomb icon of a row: the unnamed clip right after its label. */
	static function iconAfter(box:DisplayObjectContainer, label:String):Null<DisplayObject> {
		var at = box.getChildByName(label);
		if (at == null)
			return null;
		var i = box.getChildIndex(at) + 1;
		return i < box.numChildren && StringTools.startsWith(box.getChildAt(i).name, "instance") ? box.getChildAt(i) : null;
	}

	/** The chests side by side, close together, centred in the left part; the coins in the right. */
	function reward(reward:DisplayObjectContainer):Void {
		var y = top + HEAD_H + 2 * ROW_H, cy = y + REWARD_H / 2, part = w * CHEST_PART;
		hide(reward.getChildByName("label_currentReward"));
		for (i in 0...4)
			chest(Std.downcast(reward.getChildByName("loot_0" + (i + 1)), DisplayObjectContainer), left + part / 2 + (i - 1.5) * CHEST_STEP, cy);
		var coinLeft = left + part + 16;
		for (i in 0...reward.numChildren) {
			var child = reward.getChildAt(i);
			if (StringTools.startsWith(child.name, "instance"))
				fitIn(child, 30, 0, coinLeft, cy);
		}
		var coins = Std.downcast(reward.getChildByName("coin_count"), TextField);
		if (coins != null)
			relabel(coins, commas(coins.text));
		text(coins, 26, 0.5, (coinLeft + 40 + left + w - 14) / 2, cy, null);
	}

	/** A chest by its pixels: its bounds hold the burst of light of its opening too, larger and not seen here. */
	function chest(slot:Null<DisplayObjectContainer>, x:Float, cy:Float):Void {
		if (slot == null)
			return;
		var b = pixels(slot);
		if (b == null) {
			fitIn(slot, CHEST_SIZE, 0.5, x, cy);
			return;
		}
		remember(slot);
		var from = layer.globalToLocal(slot.localToGlobal(b.topLeft)), to = layer.globalToLocal(slot.localToGlobal(b.bottomRight));
		var factor = CHEST_SIZE / Math.max(to.x - from.x, to.y - from.y);
		slot.scaleX *= factor;
		slot.scaleY *= factor;
		var middle = layer.globalToLocal(slot.localToGlobal(new Point(b.x + b.width / 2, b.y + b.height / 2)));
		shift(slot, middle.x, middle.y, x, cy);
	}

	/** What is drawn of a chest's slot, in its own units: drawn once, twice as large, and freed. */
	static function pixels(slot:DisplayObjectContainer):Null<Rectangle> {
		var b = slot.getBounds(slot);
		if (b.width <= 0 || b.height <= 0)
			return null;
		// A chest already received is grey by a filter, with which it can not be drawn here.
		var grey = [for (i in 0...slot.numChildren) slot.getChildAt(i).filters];
		for (i in 0...grey.length)
			slot.getChildAt(i).filters = [];
		var image = new BitmapData(Math.ceil(b.width * 2), Math.ceil(b.height * 2), true, 0);
		image.draw(slot, new Matrix(2, 0, 0, 2, -b.x * 2, -b.y * 2));
		for (i in 0...grey.length)
			slot.getChildAt(i).filters = grey[i];
		var seen = image.getColorBoundsRect(0xFF000000, 0, false);
		image.dispose();
		return seen.width == 0 || seen.height == 0 ? null : new Rectangle(b.x + seen.x / 2, b.y + seen.y / 2, seen.width / 2, seen.height / 2);
	}

	/**
	 * Exit to town as the spacebar tab's twin: a red button the tab's size saying EXIT, and two lines
	 * under it. Its own label is widened back so the word is not squeezed.
	 */
	function makeExit(exit:DisplayObjectContainer):Void {
		var art = exit.getChildByName("up");
		var b = (art == null ? exit : art).getBounds(layer);
		if (b.width <= 0 || b.height <= 0)
			return;
		var m = remember(exit);
		var fx = COL_W / b.width, fy = BUTTON_H / b.height;
		exit.scaleX = m.scaleX * fx;
		exit.scaleY = m.scaleY * fy;
		var label = Std.downcast(exit.getChildByName("label"), TextField);
		if (label != null) {
			remember(label);
			var middle = label.x + label.width / 2;
			label.scaleX *= fy / fx;
			label.x = middle - label.width / 2;
			relabel(label, "EXIT");
		}
		tint(exit, TO_RED);

		caption = new TextField();
		var format = label == null ? new TextFormat() : label.getTextFormat();
		format.color = 0xE6E6E6;
		format.align = TextFormatAlign.CENTER;
		caption.defaultTextFormat = format;
		caption.embedFonts = label != null && label.embedFonts;
		caption.selectable = caption.mouseEnabled = false;
		caption.multiline = true;
		caption.autoSize = TextFieldAutoSize.CENTER;
		caption.text = "TO LEAVE BACK\nTO TOWN";
		panel.addChild(caption);
		var h = caption.getBounds(layer).height;
		if (h > 0)
			caption.scaleX = caption.scaleY = caption.scaleX * CAPTION_H / h;
		placeTop();
	}

	/** Exit and its lines in the bar's last column, the tab and countdown in theirs (in view or parked). */
	function placeTop():Void {
		var cx = barX() + PAD + COL_W + GAP + CLOCK_W + GAP + COL_W / 2;
		if (exit != null) {
			var art = exit.getChildByName("up");
			centre(exit, art == null ? exit : art, cx, BAR_Y + BUTTON_DY);
			// On whole screen pixels: at a half one, its black edge at the left is not drawn.
			if (art != null && exit.stage != null) {
				var b = art.getBounds(exit.stage);
				var from = exit.parent.globalToLocal(b.topLeft), to = exit.parent.globalToLocal(new Point(Math.round(b.x), Math.round(b.y)));
				exit.x += to.x - from.x;
				exit.y += to.y - from.y;
			}
		}
		if (caption != null)
			centre(caption, caption, cx, BAR_Y + CAPTION_DY);
		if (tabClip != null)
			tab(tabClip);
		countdown(null, null);
	}

	/** A green button of ours on the panel (x, y in the layer's units): an arrow drawn by paint(). */
	function makeButton(x:Float, y:Float, onUse:Void->Void):UIButton {
		var at = toPanel(x, y), end = toPanel(x + 1, y + 1);
		var clip = new MovieClip();
		clip.x = at.x;
		clip.y = at.y;
		clip.scaleX = end.x - at.x;
		clip.scaleY = end.y - at.y;
		panel.addChild(clip);
		var b = new UIButton(game, clip);
		b.rolloverFilter = DBGlobal.UI_ROLLOVER_FILTER;
		b.releaseCallback = onUse;
		return b;
	}

	/**
	 * Puts our buttons in the game's menu once it is open: Up from Use is the box's arrow, then the bar's.
	 * While the box is hidden its bombs can not be seen, so the keys must not be on one: the box's arrow
	 * takes them, and Down does not lead back.
	 */
	public function link():Void {
		if (panel == null || boxButton == null || menus.getTopUILayer() != MENU)
			return;
		if (use == null) {
			for (one in menus.collectCurrentLayerObjects()) {
				var button = Std.downcast((one : Dynamic), UIObject);
				if (button != null && button.root != null && button.root.name == BOMB + "buy_me")
					use = button;
			}
			if (use == null)
				return;
			barButton.isAbove(boxButton);
			use.upNavigation = boxButton;
		}
		if (boxHidden) {
			boxButton.clearDownNavigation();
			if (onBomb())
				menus.setFocusedUiObject(boxButton);
		} else if (boxButton.downNavigation == null)
			boxButton.downNavigation = use;
	}

	/** The menu keys are on one of the game's bomb buttons. */
	function onBomb():Bool {
		var on = menus.focusedUiObject;
		return on != null && on.root != null && StringTools.startsWith(on.root.name, BOMB);
	}

	/** Tab: the box's arrow, then the bar's, and back, never a bomb. True once it moved. */
	public function nextArrow():Bool {
		link();
		if (use == null || menus.getTopUILayer() != MENU)
			return false;
		menus.setFocusedUiObject(menus.focusedUiObject == boxButton ? barButton : boxButton);
		return true;
	}

	/** Enter on a bomb of the hidden box: the keys go to the arrow instead. True when that was so. */
	public function sparesBomb():Bool {
		if (!boxHidden || menus.getTopUILayer() != MENU || !onBomb())
			return false;
		link();
		return true;
	}

	function onBoxButton():Void {
		hideBox(!boxHidden);
		if (onToggle != null)
			onToggle(boxHidden ? "box hidden" : "box shown");
	}

	function onBarButton():Void {
		setBar(!barHidden);
		if (onToggle != null)
			onToggle(barHidden ? "bar hidden" : "bar shown");
	}

	function setBar(hidden:Bool):Void {
		barHidden = hidden;
		placeTop();
		paint();
	}

	/** The box (or nothing, hidden) and both buttons: an arrow right to hide, left to show. */
	function paint():Void {
		var g = back.graphics;
		g.clear();
		if (!boxHidden) {
			frame(g, 0, w, boxH);
			g.lineStyle(1, 0xFFCC00, 0.35);
			var lines = boxH > HEAD_H + 2 * ROW_H ? [HEAD_H, HEAD_H + ROW_H, HEAD_H + 2 * ROW_H] : [HEAD_H, HEAD_H + ROW_H];
			for (y in lines) {
				g.moveTo(10, y);
				g.lineTo(w - 10, y);
			}
			if (lines.length == 3) {
				g.moveTo(w * CHEST_PART, HEAD_H + 2 * ROW_H + 10);
				g.lineTo(w * CHEST_PART, boxH - 10);
			}
		}
		arrow(boxButton, boxHidden ? LEFT : RIGHT);
		arrow(barButton, barHidden ? DOWN : UP);
	}

	/** Which way a button's arrow points: the box hides to the right, the bar upwards. */
	static inline final RIGHT = 0;

	static inline final LEFT = 1;

	static inline final UP = 2;

	static inline final DOWN = 3;

	static function arrow(b:UIButton, way:Int):Void {
		var g = b.root.graphics;
		g.clear();
		g.lineStyle(1, 0x0E4A12);
		g.beginFill(0x2E9E3A);
		g.drawRoundRect(0, 0, BUTTON_W, 32, 8, 8);
		g.endFill();
		g.lineStyle();
		g.beginFill(0xFFFFFF);
		// A triangle around the middle (17, 16), its point towards `way`.
		var tip = [[24.0, 16], [10.0, 16], [17.0, 9], [17.0, 23]][way];
		var base = [[[12.0, 8], [12.0, 24]], [[22.0, 8], [22.0, 24]], [[9.0, 21], [25.0, 21]], [[9.0, 11], [25.0, 11]]][way];
		g.moveTo(base[0][0], base[0][1]);
		g.lineTo(base[1][0], base[1][1]);
		g.lineTo(tip[0], tip[1]);
		g.endFill();
	}

	/** The frame both share: dark brown, a thin gold edge. */
	static function frame(g:Graphics, y:Float, w:Float, h:Float):Void {
		g.lineStyle(2, 0xFFCC00, 0.9);
		g.beginFill(0x2A1A0C, 0.92);
		g.drawRoundRect(0, y, w, h, 16, 16);
		g.endFill();
	}

	/**
	 * Hidden, only the box's button stays. The rest is made transparent and click-through, not hidden,
	 * so the game showing or hiding a bomb meanwhile is kept. Exit and its lines belong to the bar.
	 */
	function hideBox(on:Bool):Void {
		if (panel == null || back == null || on == (tucked.length > 0))
			return;
		boxHidden = on;
		if (on) {
			for (i in 0...panel.numChildren) {
				var child = panel.getChildAt(i);
				if (child == back || child == boxButton.root || child == barButton.root || child == exit || child == caption)
					continue;
				tucked.push(new Moved(child));
				child.alpha = 0;
				setMouse(child, false, false);
			}
		} else
			untuck();
		paint();
		link();
	}

	function untuck():Void {
		for (m in tucked) {
			m.obj.alpha = m.alpha;
			setMouse(m.obj, m.mouse, m.mouseChildren);
		}
		tucked = [];
	}

	static function setMouse(obj:DisplayObject, mouse:Bool, children:Bool):Void {
		var clip = Std.downcast(obj, InteractiveObject);
		if (clip != null)
			clip.mouseEnabled = mouse;
		var box = Std.downcast(obj, DisplayObjectContainer);
		if (box != null)
			box.mouseChildren = children;
	}

	/** Everything given back as the game had it (what matters: the countdown, kept for the floor). */
	public function restore():Void {
		for (m in concealed)
			m.obj.alpha = m.alpha;
		concealed = [];
		untuck();
		for (m in moved)
			m.give();
		moved = [];
		// The game's Use is destroyed with the panel; without its panel's end, it forgets our button.
		if (use != null && use.root != null)
			use.clearUpNavigation();
		use = null;
		for (button in [boxButton, barButton])
			if (button != null) {
				button.detach();
				button.destroy();
			}
		var own:Array<Null<DisplayObject>> = [back, caption, bar];
		for (ours in own)
			if (ours != null && ours.parent != null)
				ours.parent.removeChild(ours);
		panel = tabClip = exit = null;
		clock = intro = null;
		back = boxButton = barButton = bar = null;
		caption = null;
	}

	function hide(obj:Null<DisplayObject>):Void {
		if (obj == null)
			return;
		remember(obj).hid = true;
		obj.visible = false;
	}

	/** The colours swapped by `matrix` (a filter: drawn once, not per frame). */
	function tint(obj:DisplayObject, matrix:Array<Float>):Void {
		remember(obj);
		obj.filters = [new ColorMatrixFilter(matrix)];
	}

	function relabel(field:TextField, words:String):Void {
		var m = remember(field);
		if (m.text == null)
			m.text = field.text;
		field.text = words;
	}

	/**
	 * A text field shrunk to its text first, so it is measured by its letters, not its box; recoloured
	 * when `color` is given.
	 */
	function text(obj:Null<DisplayObject>, height:Float, anchor:Float, x:Float, cy:Float, color:Null<Int>):Null<TextField> {
		var field = Std.downcast(obj, TextField);
		if (field == null)
			return null;
		var m = remember(field);
		if (m.format == null) {
			m.format = field.getTextFormat();
			m.autoSize = field.autoSize;
		}
		var format = field.getTextFormat();
		if (anchor == 0.5)
			format.align = TextFormatAlign.CENTER;
		if (color != null)
			format.color = color;
		field.setTextFormat(format);
		field.autoSize = anchor == 0.5 ? TextFieldAutoSize.CENTER : TextFieldAutoSize.LEFT;
		fitIn(field, height, anchor, x, cy);
		return field;
	}

	/** Shrunk further, keeping its left edge and middle, when wider than `max`. */
	function fitWidth(obj:Null<DisplayObject>, max:Float):Void {
		if (obj == null)
			return;
		var b = obj.getBounds(layer);
		if (b.width > max && max > 0)
			put(obj, max / b.width, 0, b.x, b.y + b.height / 2);
	}

	/**
	 * `obj` scaled to `height`, placed with its anchor (0 left, 0.5 centre, 1 right) at x and centred on
	 * cy; measured by what shows of it, or by `measure` (a part of it) when given.
	 */
	function fitIn(obj:Null<DisplayObject>, height:Float, anchor:Float, x:Float, cy:Float, ?measure:DisplayObject):Void {
		if (obj == null)
			return;
		var b = measure == null ? seen(obj) : measure.getBounds(layer);
		if (b.height <= 0)
			return;
		put(obj, height / b.height, anchor, x, cy, measure);
	}

	function put(obj:DisplayObject, factor:Float, anchor:Float, x:Float, cy:Float, ?measure:DisplayObject):Void {
		remember(obj);
		obj.scaleX *= factor;
		obj.scaleY *= factor;
		var b = measure == null ? seen(obj) : measure.getBounds(layer);
		shift(obj, b.x + b.width * anchor, b.y + b.height / 2, x, cy);
	}

	/** `obj` moved so the middle of `measure` (itself or a part of it) lands on (x, y). */
	function centre(obj:DisplayObject, measure:DisplayObject, x:Float, y:Float):Void {
		var b = seen(measure);
		shift(obj, b.x + b.width / 2, b.y + b.height / 2, x, y);
	}

	/** `obj` moved so the layer's point (fromX, fromY) lands on (x, y), in its parent's units. */
	function shift(obj:DisplayObject, fromX:Float, fromY:Float, x:Float, y:Float):Void {
		var from = obj.parent.globalToLocal(layer.localToGlobal(new Point(fromX, fromY)));
		var to = obj.parent.globalToLocal(layer.localToGlobal(new Point(x, y)));
		obj.x += to.x - from.x;
		obj.y += to.y - from.y;
	}

	/** What shows of `obj`: its visible children only (bounds count hidden ones too, like a chest's spare art). */
	function seen(obj:DisplayObject):Rectangle {
		var box = Std.downcast(obj, DisplayObjectContainer);
		var out:Null<Rectangle> = null;
		if (box != null)
			for (i in 0...box.numChildren) {
				var child = box.getChildAt(i);
				if (child.visible)
					out = out == null ? child.getBounds(layer) : out.union(child.getBounds(layer));
			}
		return out == null ? obj.getBounds(layer) : out;
	}

	inline function toPanel(x:Float, y:Float):Point
		return panel.globalToLocal(layer.localToGlobal(new Point(x, y)));

	function remember(obj:DisplayObject):Moved {
		for (m in moved)
			if (m.obj == obj)
				return m;
		var m = new Moved(obj);
		moved.push(m);
		return m;
	}

	/** The game's spacebar tab on the pop-up layer (a pop-up of its own with a "tab" and a "label"), not one we are done with. */
	public static function spacebarTab(popups:DisplayObject):Null<DisplayObjectContainer> {
		var layer = Std.downcast(popups, DisplayObjectContainer);
		if (layer == null)
			return null;
		for (i in 0...layer.numChildren) {
			var holder = Std.downcast(layer.getChildAt(i), DisplayObjectContainer);
			if (holder == null || !holder.visible)
				continue;
			if (holder.getChildByName("tab") != null && holder.getChildByName("label") != null)
				return holder;
			for (k in 0...holder.numChildren) {
				var box = Std.downcast(holder.getChildAt(k), DisplayObjectContainer);
				if (box != null && box.visible && box.getChildByName("tab") != null && box.getChildByName("label") != null)
					return box;
			}
		}
		return null;
	}

	/** `name` at most `depth` levels under `node`. */
	public static function find(node:DisplayObject, name:String, depth:Int):Null<DisplayObject> {
		if (node.name == name)
			return node;
		var box = Std.downcast(node, DisplayObjectContainer);
		if (box == null || depth <= 0)
			return null;
		for (i in 0...box.numChildren) {
			var hit = find(box.getChildAt(i), name, depth - 1);
			if (hit != null)
				return hit;
		}
		return null;
	}

	/** 191897 -> 191,897 (digits only; anything else is left as the game wrote it). */
	static function commas(text:String):String {
		var digits = StringTools.trim(text);
		if (!~/^[0-9]+$/.match(digits))
			return text;
		var out = "";
		var n = digits.length;
		for (i in 0...n) {
			if (i > 0 && (n - i) % 3 == 0)
				out += ",";
			out += digits.charAt(i);
		}
		return out;
	}
}

/** What a piece was before we moved, hid, retinted or relabelled it. */
class Moved {
	public var obj:DisplayObject;

	public var x:Float;

	public var y:Float;

	public var scaleX:Float;

	public var scaleY:Float;

	public var visible:Bool;

	/**
	 * We hid it, so its visibility is ours to give back. Otherwise it stays the game's: the game hides the
	 * countdown's "ENTIRE TEAM DOWN" once you are revived, and giving back what it was would show it again.
	 */
	public var hid:Bool = false;

	public var alpha:Float;

	public var filters:Array<BitmapFilter>;

	public var mouse:Bool = true;

	public var mouseChildren:Bool = true;

	/** A text field's words, format and sizing, once we change them. */
	public var text:Null<String>;

	public var format:Null<TextFormat>;

	public var autoSize:TextFieldAutoSize;

	public function new(obj:DisplayObject) {
		this.obj = obj;
		x = obj.x;
		y = obj.y;
		scaleX = obj.scaleX;
		scaleY = obj.scaleY;
		visible = obj.visible;
		alpha = obj.alpha;
		filters = obj.filters;
		var clip = Std.downcast(obj, InteractiveObject);
		if (clip != null)
			mouse = clip.mouseEnabled;
		var box = Std.downcast(obj, DisplayObjectContainer);
		if (box != null)
			mouseChildren = box.mouseChildren;
	}

	public function give():Void {
		obj.x = x;
		obj.y = y;
		obj.scaleX = scaleX;
		obj.scaleY = scaleY;
		if (hid)
			obj.visible = visible;
		obj.filters = filters;
		var clip = Std.downcast(obj, InteractiveObject);
		if (clip != null)
			clip.mouseEnabled = mouse;
		var box = Std.downcast(obj, DisplayObjectContainer);
		if (box != null)
			box.mouseChildren = mouseChildren;
		var field = Std.downcast(obj, TextField);
		if (field == null)
			return;
		if (text != null)
			field.text = text;
		if (format != null) {
			field.autoSize = autoSize;
			field.setTextFormat(format);
		}
	}
}
