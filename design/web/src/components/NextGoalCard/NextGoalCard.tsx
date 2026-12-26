import { FoldButton } from "../FirstStepsCard/FirstStepsCard";
import { Glass } from "../Glass/Glass";
import { Icon } from "../Icon/Icon";
import "./NextGoalCard.css";

export interface NextGoalRow {
  /** "Bake bread", "20 merchants: you have 12" ... */
  title: string;
  /** How to get there: "Grain farm, quern house and bakery." A ticked row has none. */
  reason?: string;
  /** Ticked: a green filled check, and the row leads nowhere. */
  met?: boolean;
}

export interface NextGoalCardProps {
  /** "Next goal: Merchants", "Next goal: The Renaissance". */
  title?: string;
  /** The folded capsule's words before the count: "Merchants". */
  name?: string;
  /** The line under the title. An age's card has none. */
  subtitle?: string;
  rows?: NextGoalRow[];
  /** The one-line capsule, "Merchants 1/5". */
  collapsed?: boolean;
  onFold?: () => void;
  onExpand?: () => void;
  /** An open row was tapped. */
  onRow?: (row: NextGoalRow) => void;
}

/** A northern town at the start: the beer is made, the rest is open. */
export const defaultMerchantRows: NextGoalRow[] = [
  { title: "Food all year round", reason: "A farm feeds about 5 people, in winter 2 or 3." },
  { title: "Bake bread", reason: "Grain farm, quern house and bakery." },
  { title: "Weave cloth", reason: "Research Weaving, then sheep farm and weaver." },
  { title: "Brew beer", met: true },
  { title: "Make tools", reason: "Research Mining and Metallurgy. Then mine, charcoal burner, smelter and toolsmith." },
];

/**
 * The card that takes First steps' place once they are done: one goal, a row
 * for each thing it needs, and a tap on an open row goes there.
 */
export function NextGoalCard({
  title = "Next goal: Merchants",
  name = "Merchants",
  subtitle,
  rows = defaultMerchantRows,
  collapsed = false,
  onFold,
  onExpand,
  onRow,
}: NextGoalCardProps) {
  const count = `${rows.filter((row) => row.met).length}/${rows.length}`;
  if (collapsed) {
    return (
      <button type="button" className="cb-first-steps-capsule" onClick={onExpand}>
        <Glass shape="capsule" padding="0 12px" className="cb-first-steps-capsule__glass">
          <span className="cb-first-steps-capsule__title">
            {name} {count}
          </span>
        </Glass>
      </button>
    );
  }
  return (
    <Glass radius={12} padding="12px 14px" className="cb-first-steps cb-next-goal">
      <div className="cb-first-steps__header">
        <span className="cb-headline">{title}</span>
        <span className="cb-first-steps__count">{count}</span>
        <span style={{ flex: 1 }} />
        <FoldButton onFold={onFold} />
      </div>
      {subtitle ? <div className="cb-caption cb-secondary">{subtitle}</div> : null}
      {rows.map((row) => (
        <button key={row.title} type="button" className="cb-next-goal__row" disabled={row.met} onClick={() => onRow?.(row)}>
          <Icon
            name={row.met ? "checkmark.circle.fill" : "circle"}
            size={15}
            color={row.met ? "var(--cb-green)" : "var(--cb-secondary-label)"}
          />
          <span className="cb-first-steps__text">
            <span className={`cb-first-steps__title ${row.met ? "cb-secondary" : ""}`}>{row.title}</span>
            {row.reason && !row.met ? <span className="cb-caption cb-secondary">{row.reason}</span> : null}
          </span>
          {row.met ? null : <Icon name="chevron.right" size={12} color="var(--cb-secondary-label)" />}
        </button>
      ))}
    </Glass>
  );
}
