import { atomWithStorage } from "jotai/utils"

// Default marketplace URL (use community Seanime Marketplace on Aniwatch iOS for 1-tap streaming/manga/torrent providers)
export const COMMUNITY_MARKETPLACE_URL = "https://raw.githubusercontent.com/Bas1874/Seanime-Marketplace/main/Marketplace/Main.json"
export const DEFAULT_MARKETPLACE_URL =
    typeof navigator !== "undefined" && /Aniwatch\/iOS/i.test(navigator.userAgent)
        ? COMMUNITY_MARKETPLACE_URL
        : ""

// Atom to store the marketplace URL in localStorage
export const marketplaceUrlAtom = atomWithStorage<string>(
    "marketplace-url",
    DEFAULT_MARKETPLACE_URL,
    undefined,
    { getOnInit: true },
)
