import { useLayoutEffect, useRef, useState, type ReactNode } from "react";
import { WorldBackdrop, defaultIsland, defaultTown, type AreaOfEffect, type PlacedBuilding, type WorldBackdropProps } from "../WorldBackdrop/WorldBackdrop";
import type { HUDFrameProps } from "../HUDFrame/HUDFrame";
import { HUDMenuButtons, type HUDMenuButtonsProps } from "../HUDButton/HUDButton";
import { StatusPill, type GameSpeed } from "../StatusPill/StatusPill";
import { StocksPanel } from "../StocksPanel/StocksPanel";
import { StocksTray } from "../StocksTray/StocksTray";
import { BuildRail, type BuildRailItem } from "../BuildRail/BuildRail";
import { ThumbBar, type ThumbBarItem } from "../ThumbBar/ThumbBar";
import { BuildDrawer, type BuildDrawerProps } from "../BuildDrawer/BuildDrawer";
import { BuildTray, trayCategory, trayTileWidth, type BuildTrayProps } from "../BuildTray/BuildTray";
import { ToolStrip, type ToolStripProps } from "../ToolStrip/ToolStrip";
import { UndoPill, type UndoPillProps } from "../UndoPill/UndoPill";
import { Minimap, type MinimapBuilding } from "../Minimap/Minimap";
import { RejectionBanner } from "../RejectionBanner/RejectionBanner";
import { SessionBanner } from "../SessionBanner/SessionBanner";
import { Inspector, type InspectorProps } from "../Inspector/Inspector";
import { Coachmark } from "../Coachmark/Coachmark";
import { PlacementHUD } from "../PlacementHUD/PlacementHUD";
import { PlacementBar, type PlacementBarProps } from "../PlacementBar/PlacementBar";
import { DemolishQuestion, type DemolishQuestionProps } from "../DemolishQuestion/DemolishQuestion";
import { Button } from "../Button/Button";
import { FirstStepsCard, type FirstStepsCardProps } from "../FirstStepsCard/FirstStepsCard";
import { AreaCountCapsule, type AreaCountTone } from "../AreaCountCapsule/AreaCountCapsule";
import "./GameScreen.css";

export interface GameScreenProps {
  /** Screen size in px. Default 1180x820 (iPad landscape). iPhone landscape 844x390, iPad portrait 820x1180, Mac 1280x800. */
  width?: number;
  height?: number;
  /**
   * `pad` (the default), `phone` or `mac`. Touch devices add the Actions
   * button, coachmark and placement HUD; the phone has the thumb bar, hides
   * the minimap and swaps its build controls for the placement bar while
   * `placing`; the Mac shows hotkeys. `touch` is an alias of `pad`.
   */
  device?: "pad" | "phone" | "mac" | "touch";
  /**
   * `rail` (build controls on the left edge) or `dock` (along the bottom).
   * Default: `rail` when the screen is wider than tall, as in the game.
   */
  placement?: "rail" | "dock";
  /** The status pill's date, money, population and island, and the stocks tray's goods. Default: a medieval town in spring. */
  hud?: HUDFrameProps;
  /** The stocks tray is dropped down from the island button. Default false. */
  stocksOpen?: boolean;
  paused?: boolean;
  speed?: GameSpeed;
  /** Which menu buttons show at the top right. */
  menu?: HUDMenuButtonsProps;
  /** The open build drawer; it highlights its category on the rail. */
  drawer?: BuildDrawerProps;
  /** The iPhone's build tray; the thumb bar shows Done and highlights the leading tile's category. Phone only. */
  tray?: Omit<BuildTrayProps, "orientation">;
  /** The armed tool on the tool strip at the bottom. */
  tool?: ToolStripProps;
  /**
   * The undo pill of a placement, touch devices only: beside the tool strip with the rail, above
   * everything at the bottom in the dock. With the rail and a tool armed its place is kept, with or
   * without the pill, and the strip stands in the middle of the row or left of it by what that place needs.
   */
  undo?: UndoPillProps;
  /** The iPhone's demolish question, in place of the tool strip and thumb bar. Phone only. */
  question?: DemolishQuestionProps;
  /** The red rejection capsule above the tool strip. */
  rejection?: string;
  /** The parchment announcement; `onResume` makes it hold the game (the deficit hint). */
  banner?: { title: string; description: string; onResume?: () => void };
  /** The first-hour guide in the right column, as a card or (`collapsed`) a capsule. */
  firstSteps?: FirstStepsCardProps;
  /** Show the corner minimap. Default: on except on a phone. */
  minimap?: boolean;
  /** Inspector content (inspect mode only). */
  inspector?: InspectorProps;
  /** Show the iOS first-run hint. */
  coachmark?: boolean;
  /** A pending touch placement: a ghost of `art` on an empty tile, centered low on screen under the nudge HUD. */
  placing?: {
    art: PlacedBuilding["art"];
    valid?: boolean;
    /** Why an invalid ghost would be refused, under the HUD's confirm and cancel: "Tile occupied". */
    reason?: string;
    /** What the ghost's site reaches, in the count capsule over it: "18 trees in reach". */
    count?: { text: string; tone?: AreaCountTone };
    /** The gold ring on the ground, in map tiles; the ghost stands at (4, 4). */
    area?: AreaOfEffect;
    /** The iPhone's placement bar for this building. Phone only; without it the phone keeps its build controls. */
    bar?: Omit<PlacementBarProps, "art" | "reason">;
  };
  /** Map props passed to `WorldBackdrop` (map, buildings, units, zoom, season, selected). */
  world?: Omit<WorldBackdropProps, "width" | "height" | "children">;
  /** A sheet presented over the game (GoalsPanel, ResearchPanel, StandingsPanel, PauseMenu ...). */
  sheet?: ReactNode;
  /** Any extra overlay. */
  children?: ReactNode;
}

const defaultHud: HUDFrameProps = {
  date: "Spring 1203",
  timeOfDay: "day",
  money: "$1,250",
  population: "84",
  island: "Greenhold",
  stocks: [
    { good: "wood", count: 42 },
    { good: "planks", count: 18 },
    { good: "food", count: 31 },
    { good: "grain", count: 12 },
    { good: "flour", count: 6 },
    { good: "bread", count: 9 },
  ],
};

/**
 * A whole in-game screen as the game lays it out: the status pill and menu
 * buttons along the top, the stocks tray and banners under them, the build
 * rail on the left (or the dock along the bottom in portrait) with its
 * drawer, the tool strip and rejection banner at the bottom (on a phone,
 * the placement bar while `placing`, or the demolish `question`), the minimap in a corner, and optional touch overlays or a sheet. Start here for any
 * gameplay mock.
 */
export function GameScreen({
  width = 1180,
  height = 820,
  device = "pad",
  placement,
  hud = defaultHud,
  stocksOpen = false,
  paused = false,
  speed = 1,
  menu,
  drawer,
  tray,
  tool,
  undo,
  question,
  rejection,
  banner,
  firstSteps,
  minimap,
  inspector,
  coachmark,
  placing,
  world,
  sheet,
  children,
}: GameScreenProps) {
  const kind = device === "touch" ? "pad" : device;
  const touch = kind !== "mac";
  const phone = kind === "phone";
  const layout = placement ?? (width > height ? "rail" : "dock");
  // The bar and the question replace the rail or dock, the tool strip and a landscape minimap. The
  // stocks panel takes that minimap's corner too.
  const asked = phone ? question : undefined;
  const bar = phone && !asked ? placing?.bar : undefined;
  const showsMinimap = (minimap ?? !phone) && !(phone && (bar || asked || stocksOpen) && layout === "rail");
  const mapRows = world?.map ?? defaultIsland;
  const focusY = 0.62;
  const worldProps: Omit<WorldBackdropProps, "width" | "height" | "children"> =
    touch && placing
      ? {
          ...world,
          buildings: [...(world?.buildings ?? defaultTown), { art: placing.art, x: 4, y: 4, ghost: true }],
          center: { x: 4.5, y: 4.5 },
          focusY,
          // A red ghost shows no area, as it shows no count.
          area: (placing.valid ?? true) ? (placing.area ?? world?.area) : undefined,
        }
      : { ...world };
  // A waiting building's bar covers the tray.
  const openTray =
    phone && !bar && tray ? { ...tray, tileWidth: tray.tileWidth ?? trayTileWidth(width) } : undefined;
  const active: BuildRailItem | undefined =
    (openTray && trayCategory(openTray.tiles, openTray.leading)) ??
    (drawer?.category as BuildRailItem | undefined) ?? (tool?.tool === "Road" || tool?.tool === "Demolish" ? (tool.tool as BuildRailItem) : undefined);
  const map = showsMinimap ? (
    <Minimap
      map={world?.map}
      buildings={(world?.buildings ?? defaultTown) as MinimapBuilding[]}
      camera={{
        // The backdrop's own centre and zoom, the placing override included; it defaults to the map's centre.
        x: worldProps.center?.x ?? (Math.max(...mapRows.map((row) => row.length)) - 1) / 2,
        y: worldProps.center?.y ?? (mapRows.length - 1) / 2,
        tilesAcross: (width / (64 * (worldProps.zoom ?? 1.5))) * 2,
      }}
      device={kind === "mac" ? "mac" : phone ? "phone" : "pad"}
    />
  ) : null;
  const rail = phone ? (
    <ThumbBar
      placement={layout}
      building={!!openTray}
      active={(active ?? (stocksOpen ? "Stocks" : undefined)) as ThumbBarItem | undefined}
      paused={paused}
      speed={speed}
    />
  ) : (
    <BuildRail placement={layout} active={active} hotkeys={kind === "mac"} />
  );
  const replacement = asked ? (
    <DemolishQuestion {...asked} />
  ) : bar && placing ? (
    <PlacementBar {...bar} art={placing.art} reason={(placing.valid ?? true) ? undefined : placing.reason} />
  ) : null;
  const placementBar = replacement ? <div className="cb-game__place-bar">{replacement}</div> : null;
  const stocksPanel =
    phone && stocksOpen && hud.island ? (
      <div className="cb-game__stocks">
        <StocksPanel island={hud.island} stocks={hud.stocks ?? []} />
      </div>
    ) : null;
  // An open tray hides the strip, but not the first-steps guide's warning.
  const showsStrip = !!tool && !drawer && (!openTray || !!firstSteps) && !(phone && placing);
  const pill = touch && undo ? <UndoPill {...undo} /> : null;
  const reservesUndoSlot = touch && layout === "rail" && showsStrip && !(phone && stocksOpen);
  const stackRef = useStripCentering();
  const bottomStack = (
    <div className="cb-game__bottom-stack" ref={stackRef}>
      {rejection ? <RejectionBanner message={rejection} /> : null}
      {showsStrip && tool ? <ToolStrip {...tool} /> : null}
    </div>
  );
  // A phone puts its row on the left. In portrait the menus fold into More; in landscape as many as fit
  // show beside the 326pt row (`HUDMenuRow` in CityUI: 44pt buttons, 8pt apart, after the 56pt rail).
  const folds = phone && layout === "dock";
  const phonePlaces = phone && !folds ? Math.floor((width - 16 - 64 - 326) / 52) : undefined;
  // An iPad's menus fold into More to leave the pill whole, and take a second row only where even
  // the smallest pill cannot sit beside them (`WideTopBar` in CityUI: 38px buttons, 6px apart).
  const topRef = useRef<HTMLDivElement>(null);
  const [padPlaces, setPadPlaces] = useState<number>();
  const [stacked, setStacked] = useState(false);
  useLayoutEffect(() => {
    const top = topRef.current;
    const pill = top?.querySelector<HTMLElement>(".cb-status-pill");
    const menus = top?.querySelector<HTMLElement>(".cb-game__top-side--end > *");
    if (kind !== "pad" || !top || !pill || !menus) {
      setPadPlaces(undefined);
      return setStacked(false);
    }
    pill.style.flex = "none";
    pill.style.width = "max-content";
    // The name's box only reports its text's width while the text does not flex.
    const text = pill.querySelector<HTMLElement>(".cb-status-pill__island-name > .cb-status-pill__stat");
    if (text) text.style.flex = "none";
    const whole = pill.offsetWidth;
    // The smallest pill has its island name left out.
    const floor = whole - (pill.querySelector<HTMLElement>(".cb-status-pill__island-name")?.offsetWidth ?? 0);
    pill.style.flex = pill.style.width = "";
    if (text) text.style.flex = "";
    // Two 8px gaps: the empty start side keeps one.
    setPadPlaces(Math.max(Math.floor((top.clientWidth - whole - 16 + 6) / 44), 0));
    setStacked(floor + 16 + menus.offsetWidth > top.clientWidth);
  });
  const places = phone ? phonePlaces : padPlaces;
  return (
    <WorldBackdrop width={width} height={height} {...worldProps}>
      <div className={`cb-game cb-game--${layout} ${phone ? "cb-game--phone" : ""} ${kind === "pad" ? "cb-game--pad" : ""} ${stacked ? "cb-game--stacked" : ""} ${openTray ? "cb-game--tray" : ""}`}>
        <div className="cb-game__top" ref={topRef}>
          {phone ? null : <span className="cb-game__top-side" />}
          <StatusPill
            date={hud.date}
            timeOfDay={hud.timeOfDay}
            money={hud.money}
            population={hud.population.replace(/^Pop\.\s*/, "")}
            island={hud.island}
            stocksOpen={stocksOpen}
            paused={paused}
            speed={speed}
            device={kind}
          />
          <span className="cb-game__top-side cb-game__top-side--end">
            <HUDMenuButtons minimap={showsMinimap ? "shown" : "hidden"} folded={folds} places={places} {...menu} />
          </span>
        </div>
        <div className="cb-game__middle">
          <div className="cb-game__center">
            {!phone && stocksOpen && hud.island ? <StocksTray island={hud.island} stocks={hud.stocks ?? []} columns={6} /> : null}
            {banner ? <SessionBanner title={banner.title} description={banner.description} onResume={banner.onResume} /> : null}
          </div>
          <div className="cb-game__right">
            {layout === "dock" ? map : null}
            {firstSteps ? <FirstStepsCard {...firstSteps} /> : null}
          </div>
        </div>
        {placementBar ??
          (layout === "rail" ? (
            <>
              <div className="cb-game__rail">
                {rail}
                {drawer && !openTray ? <BuildDrawer columns={phone ? 4 : 3} tileWidth={phone ? 78 : 92} {...drawer} /> : null}
                {openTray ? <BuildTray {...openTray} orientation="column" /> : null}
              </div>
              <div className="cb-game__bottom">
                {!tool && inspector && inspector.lines.length > 0 ? <InspectorBlock inspector={inspector} touch={touch} /> : null}
                <div className="cb-game__strip-row">
                  {bottomStack}
                  {reservesUndoSlot ? <div className="cb-game__undo-slot">{pill}</div> : pill}
                </div>
                {stocksPanel}
                {map}
              </div>
            </>
          ) : (
            <div className="cb-game__dock">
              {pill}
              {!tool && inspector && inspector.lines.length > 0 ? <InspectorBlock inspector={inspector} touch={touch} /> : null}
              {drawer && !openTray ? <BuildDrawer columns={4} tileWidth={phone ? 78 : 92} {...drawer} /> : null}
              {/* The phone's strip sits above its tray, so arming a tool does not move the tray. */}
              {phone ? bottomStack : null}
              {stocksPanel}
              {openTray ? <BuildTray {...openTray} orientation="row" /> : null}
              {phone ? null : bottomStack}
              {rail}
            </div>
          ))}
      </div>
      {touch && placing ? (
        <div className="cb-game__placing">
          <PlacementHUD valid={placing.valid ?? true} reason={placing.reason} arrowsOnly={!!bar}>
            <span />
          </PlacementHUD>
        </div>
      ) : null}
      {touch && placing?.count && (placing.valid ?? true) ? (
        <div className="cb-game__count">
          <AreaCountCapsule text={placing.count.text} tone={placing.count.tone} />
        </div>
      ) : null}
      {touch && coachmark && !placing ? (
        <div className="cb-game__coachmark">
          <Coachmark message={phone ? "Tap Build and pick a house." : undefined} />
        </div>
      ) : null}
      {children}
      {sheet ? (
        <div className={`cb-game__scrim ${height > 600 ? "cb-game__scrim--centered" : ""}`}>
          <div className="cb-game__sheet">{sheet}</div>
        </div>
      ) : null}
    </WorldBackdrop>
  );
}

/** The chips' width with a six-digit stock, and the gap between two, as `ToolStrip` reserves them. */
const reservedChip = 74;
const chipGap = 10;

/**
 * Where the strip stands in its part of the bottom row (`StripAndUndoLayout` in CityUI): in the
 * middle of the whole row, or left of it by what the undo button's place is short of room. The
 * strip's stack keeps its part's width and is moved, by the width a six-digit stock would give it.
 */
function useStripCentering() {
  const ref = useRef<HTMLDivElement>(null);
  useLayoutEffect(() => {
    const stack = ref.current;
    const row = stack?.parentElement;
    if (!stack || !row?.classList.contains("cb-game__strip-row")) return;
    const place = () => {
      const strip = stack.querySelector<HTMLElement>(".cb-tool-strip");
      let drawn = Math.max(0, ...Array.from(stack.children, (child) => (child as HTMLElement).offsetWidth));
      if (strip) {
        const chips = Array.from(strip.querySelectorAll<HTMLElement>(".cb-good-chip"));
        const reserved = chips.length * (reservedChip + chipGap) - chipGap;
        const spare = strip.classList.contains("cb-tool-strip--stacked")
          ? reserved + 16 - strip.offsetWidth
          : chips.reduce((sum, chip) => sum + reservedChip - chip.offsetWidth, 0);
        drawn = strip.offsetWidth + Math.max(spare, 0);
      }
      const shift = Math.max(Math.min((row.clientWidth - stack.offsetWidth) / 2, (stack.offsetWidth - drawn) / 2), 0);
      stack.style.left = `${shift}px`;
    };
    place();
    // The strip takes a second row after this effect, so its width is watched.
    const observer = new ResizeObserver(place);
    [row, stack, ...Array.from(stack.children)].forEach((element) => observer.observe(element));
    return () => observer.disconnect();
  });
  return ref;
}

function InspectorBlock({ inspector, touch }: { inspector: InspectorProps; touch: boolean }) {
  return (
    <div className="cb-game__inspector">
      <Inspector {...inspector} />
      {touch ? (
        <Button variant="bordered" icon="ellipsis.circle" style={{ background: "var(--cb-material)" }}>
          Actions
        </Button>
      ) : null}
    </div>
  );
}
