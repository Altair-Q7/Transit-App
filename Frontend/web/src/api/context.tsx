import { createContext, useContext } from "react";
import type { State } from "../model";
import type { ApiClient } from "./client";
export const BackendContext = createContext<{
  api: ApiClient;
  state: State;
  refresh: () => Promise<void>;
} | null>(null);
export const useBackend = () => useContext(BackendContext);
