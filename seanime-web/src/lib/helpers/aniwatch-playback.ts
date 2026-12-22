export const dubFirst = "en,eng,english,ja,jpn,japanese"
export const japaneseFirst = "ja,jpn,japanese,en,eng,english"
export const englishCaptions = "en,eng,english"

export function prefersDub(languages: string) {
    return /^(en|eng|english)$/i.test(languages.split(",")[0].trim())
}

// Keep signs-only tracks available when there is no dialogue track.
export function dialogueFirst<T extends { label?: string, title?: string, forced?: unknown }>(tracks: T[]) {
    const partial = (t: T) => t.forced === true || /\b(signs?|songs?|forced|lyrics)\b/i.test(t.label || t.title || "")
    return [...tracks].sort((a, b) => Number(partial(a)) - Number(partial(b)))
}
