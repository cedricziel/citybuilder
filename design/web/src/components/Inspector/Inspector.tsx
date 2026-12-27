import { buildingSprites } from "../../generated/buildings";
import type { BuildingArt } from "../BuildingSprite/BuildingSprite";
import { Button } from "../Button/Button";
import { GoodIcon, goodName, type Good } from "../GoodIcon/GoodIcon";
import { Icon } from "../Icon/Icon";
import { MenuPicker } from "../MenuPicker/MenuPicker";
import { Parchment } from "../Parchment/Parchment";
import { PortButton } from "./PortButton";
import "./Inspector.css";
import { retina } from "../retina";

export interface InspectorNeed {
  good: Good;
  /** The house has it. A need it lacks shows as a highlighted chip tagged "short". */
  met: boolean;
}

export interface InspectorRecipe {
  /** What the producer takes in per cycle; empty for a gatherer. */
  inputs: { good: Good; amount: number }[];
  outputs: { good: Good; amount: number }[];
  /** The ships a shipyard makes, which are no good. */
  ships?: number;
}

/** A building site short of materials. */
export interface InspectorWait {
  /** One line per missing good: "Waiting for planks: 0 of 4". */
  missing: { good: Good; have: number; need: number }[];
  /** What helps with the first one: "Made on this island. The next delivery comes here first." */
  help?: string;
  /** The island's market sells the first one: the green "To the market" button. */
  toMarket?: boolean;
}

/** A house without its luxury: its card says why and drops the next-tier and tax lines. */
export interface InspectorShortage {
  /** In bold, for citizens: "Only beer is missing to move up." */
  lead?: string;
  /** "The market is sold out until spring. Hops grow on Kelpwall." */
  reason: string;
  /** The green button below the card: "Show me Kelpwall" or "Go to the market". */
  action?: string;
}

export interface InspectorPort {
  /** What sails from this port already, with its Stop button. */
  voyage?: {
    good: Good;
    title: string;
    detail: string;
    /** Stop was tapped and waits for the game to go on: the button is disabled. */
    stopping?: boolean;
  };
  /** "Bring home to Ashford", above the first route's button. */
  heading?: string;
  /** What stands in the way: "Ashford needs a port first." */
  message?: string;
  /** "Show me", when the way is a missing port or shipyard. */
  showMe?: string;
  /** The green button: the good, its title and how much waits. */
  main?: { good: Good; title: string; waiting: string };
  /** Offers the "Other goods" menu beside or under the green button. */
  otherGoods?: boolean;
}

export interface InspectorShipyard {
  /** "No ship on order", "Ship on order" or "Ship ready in 0:14". */
  line: string;
  /** "Order a ship" in green, or "Cancel the order" on paper. */
  button: string;
  /** The cost under "Order a ship", or "The game is over". */
  subtitle?: string;
  order?: boolean;
  enabled?: boolean;
}

export interface InspectorProps {
  /** The building's name: "House", "Bakery". Omit for a bare list of lines. */
  title?: string;
  /** The building's sprite, drawn beside the title. */
  art?: BuildingArt;
  /** Where the building stands: "Kelpwall, your island". */
  place?: string;
  /**
   * A port on another island than home: what sails, and how to bring goods
   * home. The callout widens to 300px (350px on iPad and Mac).
   */
  port?: InspectorPort;
  /** A house's tier, drawn as a dark tag: "Peasants". */
  tier?: string;
  /** A house's residents over its capacity, 0 to 1: the olive meter. */
  residentsFill?: number;
  /** A house's needs, one chip each, in the tier's order. */
  needs?: InspectorNeed[];
  /** A producer's recipe: inputs, an arrow, outputs. */
  recipe?: InspectorRecipe;
  /** A shipyard's line, among the card's lines, and its button, below them. */
  shipyard?: InspectorShipyard;
  /** What stops the building: "Output stuck: no room for bread", on a dark red band right under the meters. */
  problem?: string;
  /** "Show me", under a road notice: opens the view of the missing road. */
  showRoadGap?: string;
  /** A building site's share of work done, 0 to 1: a bar like the residents' meter. */
  progress?: number;
  /** Why the house has no luxury, under what stops it. */
  shortage?: InspectorShortage;
  /** What the site waits for, under its bar and what stops it. */
  wait?: InspectorWait;
  /**
   * The lines every card shows, in caption type: "Trees in reach: 9",
   * "Next: Citizens need planks". What stops the building goes in `problem`.
   */
  lines: string[];
  /** A house's other lines, shown when `expanded`. Without it there is no Details button. */
  details?: string[];
  /** Details is open. */
  expanded?: boolean;
  onToggleDetails?: () => void;
  /**
   * The town center's Market button on iPhone, iPad and Mac, in green: the wished good's icon,
   * "Your citizens want beer" while they do, and grey after the game ("The game is over").
   */
  market?: { icon?: Good; wish?: string; enabled?: boolean };
  /** The gallery's commission button: its title and whether the city can afford it. */
  commission?: { title: string; enabled: boolean };
  /** The caravanserai's export picker: the options and the selected one. */
  exportPicker?: { options: string[]; selected: string };
  onCommission?: () => void;
  onPickExport?: (option: string) => void;
  onBring?: (good: Good) => void;
  onStop?: () => void;
  onShowMe?: () => void;
  onShowRoadGap?: () => void;
  onOtherGoods?: () => void;
  onMarket?: () => void;
  onShipyard?: (order: boolean) => void;
  onToMarket?: () => void;
  onShortage?: () => void;
}

/** The inspector callout beside the selected building, on parchment. */
export function Inspector({
  title,
  art,
  place,
  port,
  tier,
  residentsFill,
  needs,
  recipe,
  shipyard,
  problem,
  progress,
  shortage,
  wait,
  lines,
  details,
  expanded,
  onToggleDetails,
  market,
  commission,
  exportPicker,
  onCommission,
  onPickExport,
  onBring,
  onStop,
  onShowMe,
  showRoadGap,
  onShowRoadGap,
  onOtherGoods,
  onMarket,
  onShipyard,
  onToMarket,
  onShortage,
}: InspectorProps) {
  if (lines.length === 0 && !title) return null;
  return (
    <Parchment radius={10} padding="10px 12px" className={`cb-inspector${port ? " cb-inspector--port" : ""}`}>
      {title ? (
        <div className="cb-inspector__head">
          {art ? <img className="cb-inspector__art" {...retina(buildingSprites[art])} alt="" /> : null}
          <div className="cb-inspector__titles">
            <span className="cb-parchment-title cb-inspector__title">{title}</span>
            {place ? <span className="cb-inspector__place">{place}</span> : null}
            {tier ? <span className="cb-inspector__tier">{tier}</span> : null}
          </div>
        </div>
      ) : null}
      {residentsFill !== undefined ? (
        <div className="cb-inspector__meter" role="img" aria-label={`Residents ${Math.round(residentsFill * 100)}%`}>
          <i style={{ width: `${Math.round(residentsFill * 100)}%` }} />
        </div>
      ) : null}
      {progress !== undefined ? (
        <div className="cb-inspector__meter" role="img" aria-label={`Being built, ${Math.round(progress * 100)} percent`}>
          <i style={{ width: `${Math.round(progress * 100)}%` }} />
        </div>
      ) : null}
      {problem ? (
        <div className="cb-inspector__problem">
          <Icon name="exclamationmark.triangle.fill" size={12} />
          <span>{problem}</span>
        </div>
      ) : null}
      {showRoadGap ? (
        <Button variant="bordered" icon="eye" onClick={onShowRoadGap} style={{ alignSelf: "stretch", justifyContent: "center", minHeight: 44 }}>
          {showRoadGap}
        </Button>
      ) : null}
      {shortage ? (
        <div className="cb-inspector__shortage">
          {shortage.lead ? <b>{shortage.lead} </b> : null}
          {shortage.reason}
        </div>
      ) : null}
      {wait?.missing.map((item) => (
        <div key={item.good} className="cb-inspector__wait">
          <GoodIcon good={item.good} size={22} />
          <span>
            Waiting for {goodName(item.good).toLowerCase()}: {item.have} of {item.need}
          </span>
        </div>
      ))}
      {wait?.help ? <div className="cb-inspector__line">{wait.help}</div> : null}
      {wait?.toMarket ? (
        <PortButton primary onClick={onToMarket}>
          To the market
        </PortButton>
      ) : null}
      {needs && needs.length > 0 ? (
        <div className="cb-inspector__chips">
          {needs.map((need) => (
            <span
              key={need.good}
              className={`cb-inspector__chip${need.met ? "" : " cb-inspector__chip--short"}`}
              role="img"
              aria-label={`${goodName(need.good)}, ${need.met ? "met" : "short"}`}
            >
              <GoodIcon good={need.good} size={18} />
              {goodName(need.good)}
              {need.met ? null : " · short"}
            </span>
          ))}
        </div>
      ) : null}
      {recipe ? (
        <div className="cb-inspector__recipe">
          {recipe.inputs.map((item) => (
            <span key={item.good} className="cb-inspector__chip cb-mono">
              <GoodIcon good={item.good} size={18} />
              {item.amount}
            </span>
          ))}
          {/* The arrow wraps together with what it points at. */}
          <span className="cb-inspector__yield">
            {recipe.inputs.length > 0 ? <Icon name="arrow.right" size={12} color="var(--cb-parchment-edge)" /> : null}
            {recipe.outputs.map((item) => (
              <span key={item.good} className="cb-inspector__chip cb-mono">
                <GoodIcon good={item.good} size={18} />
                {item.amount}
              </span>
            ))}
            {recipe.ships ? (
              <span className="cb-inspector__chip cb-mono">
                {recipe.ships} {recipe.ships === 1 ? "ship" : "ships"}
              </span>
            ) : null}
          </span>
        </div>
      ) : null}
      {lines.map((line) => (
        <div key={line} className="cb-inspector__line">
          {line}
        </div>
      ))}
      {shipyard ? <div className="cb-inspector__line">{shipyard.line}</div> : null}
      {shipyard ? (
        <PortButton
          primary={shipyard.order}
          disabled={shipyard.enabled === false}
          saysWhyOff
          label={[shipyard.button, shipyard.subtitle].filter(Boolean).join(", ")}
          onClick={() => onShipyard?.(shipyard.order === true)}
        >
          <span className="cb-inspector__shipyard">
            {shipyard.button}
            {shipyard.subtitle ? <small>{shipyard.subtitle}</small> : null}
          </span>
        </PortButton>
      ) : null}
      {port?.voyage ? (
        <div className="cb-inspector__voyage">
          <GoodIcon good={port.voyage.good} size={28} />
          <div className="cb-inspector__voyage-text">
            <b>{port.voyage.title}</b>
            <span>{port.voyage.detail}</span>
          </div>
          <PortButton disabled={port.voyage.stopping} onClick={onStop}>
            Stop
          </PortButton>
        </div>
      ) : null}
      {port?.heading ? <div className="cb-inspector__heading">{port.heading}</div> : null}
      {port?.message ? <div className="cb-inspector__message">{port.message}</div> : null}
      {port?.showMe ? (
        <PortButton primary onClick={onShowMe}>
          {port.showMe}
        </PortButton>
      ) : null}
      {port?.main ? (
        <div className="cb-inspector__choices">
          <PortButton primary onClick={() => onBring?.(port.main!.good)}>
            <GoodIcon good={port.main.good} size={24} />
            <span className="cb-inspector__choice">{port.main.title}</span>
            <span className="cb-inspector__waiting">{port.main.waiting}</span>
          </PortButton>
          {port.otherGoods ? <PortButton onClick={onOtherGoods}>Other goods</PortButton> : null}
        </div>
      ) : null}
      {market ? (
        <PortButton primary saysWhyOff disabled={market.enabled === false} onClick={onMarket}>
          {market.icon ? <GoodIcon good={market.icon} size={28} /> : null}
          <span className="cb-inspector__market">
            Market
            {market.wish ? <small>{market.wish}</small> : null}
          </span>
        </PortButton>
      ) : null}
      {commission ? (
        <Button variant="borderless" size="small" disabled={!commission.enabled} onClick={onCommission} style={{ alignSelf: "flex-start" }}>
          {commission.title}
        </Button>
      ) : null}
      {exportPicker ? (
        <MenuPicker label="Export" size="small" options={exportPicker.options} selected={exportPicker.selected} onChange={onPickExport} />
      ) : null}
      {expanded
        ? details?.map((line) => (
            <div key={line} className="cb-inspector__line">
              {line}
            </div>
          ))
        : null}
      {shortage?.action ? (
        <PortButton primary onClick={onShortage}>
          {shortage.action}
        </PortButton>
      ) : null}
      {details ? (
        <Button variant="borderless" size="small" onClick={onToggleDetails} style={{ alignSelf: "flex-start" }}>
          {expanded ? "Less" : "Details"}
        </Button>
      ) : null}
    </Parchment>
  );
}
