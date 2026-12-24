import type { CSSProperties } from "react";
import { BuildingSprite, type BuildingArt } from "../BuildingSprite/BuildingSprite";
import { InsetList, ListRow } from "../InsetList/InsetList";
import { Sheet } from "../Sheet/Sheet";
import "./SavedTowns.css";

export interface SavedTown {
  /** The town's name, or its scenario's or chapter's title. While nothing is known: the save's date. */
  title: string;
  /** A campaign or scenario town: listed in the second section. */
  campaign?: boolean;
  /** "The Long Chronicle · Chapter 3" or "Scenario". */
  subtitle?: string;
  /** A finished campaign or scenario town. */
  result?: "won" | "lost";
  /** "Medieval · 1206 · 184 residents", or "1208 · 96 residents · 2 of 4 goals" for a chapter. */
  detail?: string;
  /** "Played 2 hours ago". */
  played?: string;
  /** Drawn by age: `vineyard`, `house`, `guild-hall`, `smelter`, `monument`. */
  picture?: BuildingArt;
  /** The save is still loading: a spinner stands where the picture goes. */
  loading?: boolean;
  /** The save can't be loaded: the row is disabled and says so. */
  unreadable?: boolean;
  /** A newer version of the game saved it: the row is disabled and says so. */
  needsUpdate?: boolean;
}

export interface SavedTownsProps {
  /** Every saved town, newest first. */
  towns: SavedTown[];
  /** Sheet width in px. Default 100% of the parent. */
  width?: number;
  /** Sheet height in px; the list scrolls past it. Default auto. */
  height?: number;
  style?: CSSProperties;
  onClose?: () => void;
  /** A readable row was tapped. */
  onOpen?: (town: SavedTown) => void;
  /** The ··· button of a town with details, which offers "Rename…" and "Delete…". */
  onMenu?: (town: SavedTown) => void;
  /** The rename dialog over the sheet. `name` is what the field holds, up to 24
   * characters; `original` shows in an emptied field, and saving brings it back. */
  rename?: { name: string; original: string };
  /** The confirmation after "Delete…", over the sheet. `name` is the row's title. */
  confirmDelete?: { name: string };
  /** A deletion that failed: the town is still listed, and the player is told. */
  deleteFailed?: { name: string };
}

const sections = [
  { header: "Free play", campaign: false },
  { header: "Campaigns and scenarios", campaign: true },
];

/** Wraps only between the items of a line, after a separator, as the game does. */
const unbroken = (line: string) =>
  line
    .split(" · ")
    .map((item) => item.split(" ").join("\u00a0"))
    .join("\u00a0· ");

type RowProps = { town: SavedTown } & Pick<SavedTownsProps, "onOpen" | "onMenu">;

function Row({ town, onOpen, onMenu }: RowProps) {
  const warning = town.needsUpdate ? "Update the game to open this town" : town.unreadable ? "This town can't be opened" : null;
  return (
    <ListRow onClick={warning ? undefined : () => onOpen?.(town)}>
      <div className={warning ? "cb-saved-town cb-saved-town--closed" : "cb-saved-town"}>
        <div className="cb-saved-town__picture" aria-hidden="true">
          {town.loading ? <span className="cb-saved-town__spinner" /> : null}
          {town.picture && !town.loading ? <BuildingSprite building={town.picture} /> : null}
        </div>
        <div className="cb-saved-town__text">
          <div className="cb-saved-town__title">
            {town.title}
            {town.result ? (
              <span className={`cb-saved-town__result cb-saved-town__result--${town.result}`}>
                {town.result === "won" ? "✓ Won" : "Lost"}
              </span>
            ) : null}
          </div>
          {town.subtitle ? <div className="cb-saved-town__accent">{town.subtitle}</div> : null}
          {town.detail ? <div className="cb-saved-town__line">{unbroken(town.detail)}</div> : null}
          {warning ? (
            <div className="cb-saved-town__accent">▲ {warning}</div>
          ) : town.played ? (
            <div className="cb-saved-town__line">{town.played}</div>
          ) : null}
        </div>
        {town.detail && !town.loading ? (
          <button
            type="button"
            className="cb-saved-town__menu"
            aria-label={`More actions for ${town.title}`}
            onClick={(event) => {
              event.stopPropagation();
              onMenu?.(town);
            }}
          >
            <span aria-hidden="true">···</span>
          </button>
        ) : null}
      </div>
    </ListRow>
  );
}

const graphemes = new Intl.Segmenter(undefined, { granularity: "grapheme" });

/** As far as the game's field takes `draft`: 24 characters as the player sees
 * them, not counting leading spaces, which are trimmed. `maxLength` counts
 * UTF-16 units, so it would cut a name of emoji short. */
function limited(draft: string) {
  const leading = draft.length - draft.trimStart().length;
  return Array.from(graphemes.segment(draft), (part) => part.segment)
    .slice(0, leading + 24)
    .join("");
}

/** Cuts as the name is typed or pasted. */
function limit(field: HTMLInputElement) {
  const name = limited(field.value);
  if (name !== field.value) field.value = name;
}

function RenameDialog({ name, original }: { name: string; original: string }) {
  return (
    <div className="cb-rename">
      <div className="cb-rename__alert" role="dialog" aria-label="Rename Town">
        <div className="cb-rename__title">Rename Town</div>
        <input
          className="cb-rename__field"
          aria-label="Town name"
          defaultValue={limited(name)}
          placeholder={original}
          // Text still being composed, as with an input method, is left alone.
          onInput={(event) => {
            if (!(event.nativeEvent as InputEvent).isComposing) limit(event.currentTarget);
          }}
          onCompositionEnd={(event) => limit(event.currentTarget)}
        />
        <div className="cb-rename__buttons">
          <button type="button">Cancel</button>
          <button type="button" className="cb-rename__confirm">
            Rename
          </button>
        </div>
      </div>
    </div>
  );
}

function DeleteDialog({ title, message, buttons }: { title: string; message: string; buttons: [string, boolean][] }) {
  return (
    <div className="cb-rename cb-delete">
      <div className="cb-rename__alert" role="alertdialog" aria-label={title}>
        <div className="cb-rename__title">{title}</div>
        <div className="cb-delete__message">{message}</div>
        <div className="cb-rename__buttons cb-delete__buttons">
          {buttons.map(([label, destructive]) => (
            <button key={label} type="button" className={destructive ? "cb-delete__destructive" : undefined}>
              {label}
            </button>
          ))}
        </div>
      </div>
    </div>
  );
}

/** The "Your Towns" sheet: free play, then campaigns and scenarios; a tap opens
 * the town, its ··· button renames or deletes it. */
export function SavedTowns(props: SavedTownsProps) {
  const { towns, width, height, style, onClose, onOpen, onMenu, rename, confirmDelete, deleteFailed } = props;
  const sheet = (
    <Sheet title="Your Towns" doneLabel="Close" onDone={onClose} width={width} height={height} style={style}>
      {sections.map(({ header, campaign }) => {
        const rows = towns.filter((town) => Boolean(town.campaign) === campaign);
        return rows.length ? (
          <InsetList key={header} header={header}>
            {rows.map((town, index) => (
              <Row key={index} town={town} onOpen={onOpen} onMenu={onMenu} />
            ))}
          </InsetList>
        ) : null;
      })}
    </Sheet>
  );
  if (!rename && !confirmDelete && !deleteFailed) return sheet;
  return (
    <div className="cb-rename-host" style={{ width }}>
      {sheet}
      {rename ? <RenameDialog {...rename} /> : null}
      {confirmDelete ? (
        <DeleteDialog
          title={`Delete “${confirmDelete.name}”?`}
          message="This removes the town and its earlier saves from this device. You can’t undo it."
          buttons={[
            ["Delete Town", true],
            ["Keep Town", false],
          ]}
        />
      ) : null}
      {deleteFailed ? (
        <DeleteDialog
          title={`“${deleteFailed.name}” couldn’t be deleted`}
          message="The town is still here. Try again."
          buttons={[["OK", false]]}
        />
      ) : null}
    </div>
  );
}
