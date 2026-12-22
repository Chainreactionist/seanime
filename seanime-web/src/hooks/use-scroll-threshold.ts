import { useEffect, useState } from "react"

/**
 * Returns true when `window.scrollY > threshold`.
 * Uses a passive scroll listener and only triggers a React state update
 * when crossing the threshold.
 */
export function useScrollThreshold(threshold: number): boolean {
    const [passed, setPassed] = useState(() =>
        typeof window !== "undefined" ? window.scrollY > threshold : false,
    )

    useEffect(() => {
        const handleScroll = () => {
            const next = window.scrollY > threshold
            setPassed((prev) => (prev === next ? prev : next))
        }

        handleScroll()
        window.addEventListener("scroll", handleScroll, { passive: true })
        return () => {
            window.removeEventListener("scroll", handleScroll)
        }
    }, [threshold])

    return passed
}
