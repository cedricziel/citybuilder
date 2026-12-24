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
  /** A damaged town with a save that still opens: the row offers "Earlier saves". */
  earlierSaves?: boolean;
}

export interface TownSave {
  kind: "previous" | "checkpoint" | "sessionStart";
  /** "Summer 1206 · 171 residents". */
  detail: string;
  /** "20:20", "Yesterday, 21:15" or "December 20, 20:20". */
  time: string;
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
  /** The ··· button of a town with details, which offers "Earlier Saves…", "Rename…" and "Delete…". */
  onMenu?: (town: SavedTown) => void;
  /** The rename dialog over the sheet. `name` is what the field holds, up to 24
   * characters; `original` shows in an emptied field, and saving brings it back. */
  rename?: { name: string; original: string };
  /** The confirmation after "Delete…", over the sheet. `name` is the row's title. */
  confirmDelete?: { name: string };
  /** A deletion that failed: the town is still listed, and the player is told. */
  deleteFailed?: { name: string };
  /** The page of one town's earlier saves, in place of the list. Each save is
   * listed once, newest first; `now` is there to compare and can't be tapped.
   * A damaged town has no `now`. */
  earlier?: { name: string; now?: { detail: string; time: string }; saves: TownSave[] };
  /** The confirmation after a tapped save: `copy` is the new town's name. */
  confirmEarlier?: { copy: string; time: string; name: string };
  /** "Earlier saves" on a damaged town's row. */
  onEarlier?: (town: SavedTown) => void;
  onOpenSave?: (save: TownSave) => void;
  onBack?: () => void;
}

const saveNames = { previous: "Previous save", checkpoint: "Checkpoint", sessionStart: "Start of last session" };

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

type RowProps = { town: SavedTown } & Pick<SavedTownsProps, "onOpen" | "onMenu" | "onEarlier">;

function Row({ town, onOpen, onMenu, onEarlier }: RowProps) {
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
          {town.unreadable && town.earlierSaves ? (
            <button
              type="button"
              className="cb-saved-town__earlier"
              onClick={(event) => {
                event.stopPropagation();
                onEarlier?.(town);
              }}
            >
              Earlier saves ›
            </button>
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

type DialogButton = [label: string, role?: "destructive" | "default"];

const buttonClasses = { destructive: "cb-delete__destructive", default: "cb-rename__confirm" };

function ChoiceDialog({ title, message, buttons }: { title: string; message: string; buttons: DialogButton[] }) {
  return (
    <div className="cb-rename cb-delete">
      <div className="cb-rename__alert" role="alertdialog" aria-label={title}>
        <div className="cb-rename__title">{title}</div>
        <div className="cb-delete__message">{message}</div>
        <div className="cb-rename__buttons cb-delete__buttons">
          {buttons.map(([label, role]) => (
            <button key={label} type="button" className={role ? buttonClasses[role] : undefined}>
              {label}
            </button>
          ))}
        </div>
      </div>
    </div>
  );
}

function SaveRow({ name, detail, time }: { name: string; detail: string; time: string }) {
  return (
    <div className="cb-earlier__row">
      <div className="cb-saved-town__text">
        <div className="cb-saved-town__title">{name}</div>
        <div className="cb-saved-town__line">{unbroken(detail)}</div>
      </div>
      <div className="cb-saved-town__line cb-earlier__time">{time}</div>
    </div>
  );
}

type EarlierProps = NonNullable<SavedTownsProps["earlier"]> & Pick<SavedTownsProps, "onOpenSave" | "onBack">;

function EarlierSaves({ name, now, saves, onOpenSave, onBack }: EarlierProps) {
  const intro = now
    ? `${name}. An earlier save opens as a new town. This town stays as it is.`
    : `${name}. Its latest save is damaged. An earlier save opens as a new town.`;
  return (
    <>
      <button type="button" className="cb-earlier__back" onClick={onBack}>
        ‹ Your Towns
      </button>
      {saves.length ? (
        <>
          <div className="cb-earlier__intro">{intro}</div>
          <InsetList>
            {now ? (
              <ListRow>
                <div className="cb-earlier__now" aria-label="Current state">
                  <SaveRow name="Now" {...now} />
                </div>
              </ListRow>
            ) : null}
            {saves.map((save, index) => (
              <ListRow key={index} onClick={() => onOpenSave?.(save)}>
                <SaveRow name={saveNames[save.kind]} detail={save.detail} time={save.time} />
              </ListRow>
            ))}
          </InsetList>
        </>
      ) : (
        <div className="cb-earlier__empty">
          <strong>No earlier saves yet</strong>
          <div className="cb-saved-town__line">The game keeps them as you play.</div>
        </div>
      )}
    </>
  );
}

/** The "Your Towns" sheet: free play, then campaigns and scenarios; a tap opens
 * the town, its ··· button opens earlier saves, renames or deletes it. */
export function SavedTowns(props: SavedTownsProps) {
  const { towns, width, height, style, onClose, onOpen, onMenu, rename, confirmDelete, deleteFailed } = props;
  const { earlier, confirmEarlier, onEarlier, onOpenSave, onBack } = props;
  const list = (
    <Sheet title="Your Towns" doneLabel="Close" onDone={onClose} width={width} height={height} style={style}>
      {sections.map(({ header, campaign }) => {
        const rows = towns.filter((town) => Boolean(town.campaign) === campaign);
        return rows.length ? (
          <InsetList key={header} header={header}>
            {rows.map((town, index) => (
              <Row key={index} town={town} onOpen={onOpen} onMenu={onMenu} onEarlier={onEarlier} />
            ))}
          </InsetList>
        ) : null;
      })}
    </Sheet>
  );
  const sheet = earlier ? (
    <Sheet title="Earlier Saves" doneLabel="Close" onDone={onClose} width={width} height={height} style={style}>
      <EarlierSaves {...earlier} onOpenSave={onOpenSave} onBack={onBack} />
    </Sheet>
  ) : (
    list
  );
  if (!rename && !confirmDelete && !deleteFailed && !confirmEarlier) return sheet;
  return (
    <div className="cb-rename-host" style={{ width }}>
      {sheet}
      {rename ? <RenameDialog {...rename} /> : null}
      {confirmDelete ? (
        <ChoiceDialog
          title={`Delete “${confirmDelete.name}”?`}
          message="This removes the town and its earlier saves from this device. You can’t undo it."
          buttons={[
            ["Delete Town", "destructive"],
            ["Keep Town"],
          ]}
        />
      ) : null}
      {confirmEarlier ? (
        <ChoiceDialog
          title="Open as a new town?"
          message={`“${confirmEarlier.copy}” starts from the save of ${confirmEarlier.time}. “${confirmEarlier.name}” stays as it is.`}
          buttons={[
            ["Open New Town", "default"],
            ["Cancel"],
          ]}
        />
      ) : null}
      {deleteFailed ? (
        <ChoiceDialog
          title={`“${deleteFailed.name}” couldn’t be deleted`}
          message="The town is still here. Try again."
          buttons={[["OK"]]}
        />
      ) : null}
    </div>
  );
}
