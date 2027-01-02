import { Sheet } from "../Sheet/Sheet";
import { InsetList, ListRow } from "../InsetList/InsetList";
import "./ResearchPanel.css";

export interface ResearchRow {
  /** Tech name: "Milling", "Printing Press". */
  name: string;
  state: "researched" | "inProgress" | "available" | "locked";
  /** Knowledge cost. */
  cost: number;
  /** Knowledge spent so far; only read while `inProgress`. */
  progress?: number;
  /** What it unlocks: "Windmill, Bakery" or "The Renaissance age". */
  unlocks: string;
  /** Prerequisites: "Masonry, 40 citizens". Omit when there are none. */
  requires?: string;
  /**
   * "(you have 12)", after `requires` on the tech that opens the next age. It is bold, and the row is a button only
   * while the tech can be chosen, so that nothing fades the count.
   */
  youHave?: string;
}

export interface ResearchPanelProps {
  techs: ResearchRow[];
  /** What the town has, counting what went into the tech under way. */
  knowledge: number;
  /** The third house tier in the town's culture, as it reads inside a sentence. Default "citizens". */
  scholars?: string;
  /** As on a phone, where the sheet stands on parchment so that the map doesn't show through. */
  onPhone?: boolean;
  width?: number;
  height?: number;
  onChoose?: (name: string) => void;
  onDone?: () => void;
}

function stateLabel(row: ResearchRow): string {
  switch (row.state) {
    case "researched":
      return "Researched";
    case "inProgress":
      return `${row.progress ?? 0}/${row.cost}`;
    case "available":
      return `${row.cost} knowledge`;
    case "locked":
      return "Locked";
  }
}

/**
 * The research sheet: every tech as a row. Only `available` rows are tappable
 * (accent text); the rest dim, except the one with `youHave`, which stays in
 * normal text. The tech in progress shows a bar.
 */
export function ResearchPanel({ techs, knowledge, scholars = "citizens", onPhone, width, height, onChoose, onDone }: ResearchPanelProps) {
  const paper = onPhone ? "cb-sheet--parchment cb-research--paper" : undefined;
  return (
    <Sheet title="Research" onDone={onDone} width={width} height={height} className={paper}>
      <InsetList>
        <ListRow>
          <div className="cb-tech">
            <div className="cb-tech__name">Knowledge: {knowledge}</div>
            <div className="cb-tech__unlocks">Libraries make it over time, and so do {scholars} and higher.</div>
          </div>
        </ListRow>
        {techs.map((row) => {
          const isButton = !row.youHave || row.state === "available";
          return (
            <ListRow
              key={row.name}
              button={isButton}
              disabled={isButton && row.state !== "available"}
              onClick={isButton ? () => onChoose?.(row.name) : undefined}
            >
              <div className="cb-tech">
                <div className="cb-tech__head">
                  <span className="cb-tech__name">{row.name}</span>
                  <span className="cb-tech__state">{stateLabel(row)}</span>
                </div>
                <div className="cb-tech__unlocks">Unlocks: {row.unlocks}</div>
                {row.requires ? (
                  <div className={row.youHave ? "cb-tech__requires cb-tech__requires--count" : "cb-tech__requires"}>
                    Requires: {row.requires}
                    {row.youHave ? <strong> {row.youHave}</strong> : null}
                  </div>
                ) : null}
                {row.state === "inProgress" ? (
                  <div className="cb-progress" role="progressbar" aria-valuenow={row.progress ?? 0} aria-valuemax={row.cost}>
                    <div className="cb-progress__fill" style={{ width: `${Math.min(100, ((row.progress ?? 0) / row.cost) * 100)}%` }} />
                  </div>
                ) : null}
              </div>
            </ListRow>
          );
        })}
      </InsetList>
    </Sheet>
  );
}
