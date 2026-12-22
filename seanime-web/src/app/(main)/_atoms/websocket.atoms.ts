import { atom } from "jotai"
import { createContext } from "react"

export const WebSocketContext = createContext<WebSocket | null>(null)

export const websocketAtom = atom<WebSocket | null>(null)

type WebSocketMessageCallback = (payload: any) => void

const wsListeners = new Map<string, Set<WebSocketMessageCallback>>()

export function subscribeWebSocketMessage(type: string, callback: WebSocketMessageCallback): () => void {
    let listeners = wsListeners.get(type)
    if (!listeners) {
        listeners = new Set()
        wsListeners.set(type, listeners)
    }
    listeners.add(callback)
    return () => {
        listeners!.delete(callback)
        if (listeners!.size === 0) {
            wsListeners.delete(type)
        }
    }
}

export function dispatchWebSocketMessage(type: string, payload: any): void {
    const listeners = wsListeners.get(type)
    if (!listeners || listeners.size === 0) return
    for (const listener of listeners) {
        try {
            listener(payload)
        }
        catch (e) {
            console.error(`[WebSocket] Error in listener for "${type}":`, e)
        }
    }
}


