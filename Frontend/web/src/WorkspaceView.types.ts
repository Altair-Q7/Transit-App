import type { ReactNode } from "react";
import type { LucideIcon } from "lucide-react";
import type { State, Trip, Bus } from "./model";
import type { EditorKind, Change } from "./Editors";
export type OverviewStat = {
  label: string;
  value: string | number;
  sub?: string;
  icon: LucideIcon;
  tone: string;
};
export type WorkspaceViewProps = {
  state: State;
  page: string;
  platform: boolean;
  stats: OverviewStat[];
  nav: (page: string) => void;
  open: (kind: string, id: string) => void;
  edit: (kind: EditorKind, id?: string) => void;
  activeRoute: string;
  setActiveRoute: (route: string) => void;
  countActive: number;
  activeTrips: Trip[];
  issues: number;
  pendingStaff: number;
  search: string;
  filter: string;
  setFilter: (filter: string) => void;
  name: (id: string) => string;
  busName: (id: string) => string;
  routeName: (id: string) => string;
  matches: (...values: unknown[]) => boolean;
  table: (
    headers: string[],
    rows: ReactNode[],
    emptyText?: string,
  ) => ReactNode;
  tripRows: (trips: Trip[]) => ReactNode[];
  fleetTable: (buses?: Bus[]) => ReactNode;
  toolBar: (placeholder: string, options?: string[]) => ReactNode;
  rowButton: (kind: string, id: string) => ReactNode;
  setDetail: (detail: { kind: string; id: string } | null) => void;
  setReport: (value: boolean) => void;
  settingsTab: string;
  setSettingsTab: (tab: string) => void;
  change: Change;
  setResetOpen: (value: boolean) => void;
  download: (kind?: string) => void;
};
