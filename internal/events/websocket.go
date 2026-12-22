package events

import (
	"encoding/json"
	"os"
	"seanime/internal/util"
	"seanime/internal/util/result"
	"sync"
	"time"

	"github.com/davecgh/go-spew/spew"
	"github.com/gorilla/websocket"
	"github.com/rs/zerolog"
)

const wsWriteDeadline = 10 * time.Second

type WSEventManagerInterface interface {
	SendEvent(t string, payload interface{})
	SendEventTo(clientId string, t string, payload interface{}, noLog ...bool)
	GetClientIds() []string
	GetClientPlatform(clientId string) string
	SubscribeToClientEvents(id string) *ClientEventSubscriber
	SubscribeToClientNativePlayerEvents(id string) *ClientEventSubscriber
	SubscribeToClientVideoCoreEvents(id string) *ClientEventSubscriber
	SubscribeToClientMpvCoreEvents(id string) *ClientEventSubscriber
	SubscribeToClientNakamaEvents(id string) *ClientEventSubscriber
	SubscribeToClientPlaylistEvents(id string) *ClientEventSubscriber
	UnsubscribeFromClientEvents(id string)
}

type GlobalWSEventManagerWrapper struct {
	WSEventManager WSEventManagerInterface
}

var GlobalWSEventManager *GlobalWSEventManagerWrapper

func (w *GlobalWSEventManagerWrapper) SendEvent(t string, payload interface{}) {
	if w.WSEventManager == nil {
		return
	}
	w.WSEventManager.SendEvent(t, payload)
}

func (w *GlobalWSEventManagerWrapper) SendEventTo(clientId string, t string, payload interface{}, noLog ...bool) {
	if w.WSEventManager == nil {
		return
	}
	w.WSEventManager.SendEventTo(clientId, t, payload, noLog...)
}

func (w *GlobalWSEventManagerWrapper) GetClientIds() []string {
	if w.WSEventManager == nil {
		return nil
	}
	return w.WSEventManager.GetClientIds()
}

type (
	// WSEventManager holds the websocket connection instance.
	// It is attached to the App instance, so it is available to other handlers.
	WSEventManager struct {
		Conns                              []*WSConn
		Logger                             *zerolog.Logger
		hasHadConnection                   bool
		mu                                 sync.RWMutex
		eventMu                            sync.RWMutex
		clientEventSubscribers             *result.Map[string, *ClientEventSubscriber]
		clientNativePlayerEventSubscribers *result.Map[string, *ClientEventSubscriber]
		clientVideoCoreEventSubscribers    *result.Map[string, *ClientEventSubscriber]
		clientMpvCoreEventSubscribers      *result.Map[string, *ClientEventSubscriber]
		nakamaEventSubscribers             *result.Map[string, *ClientEventSubscriber]
		playlistEventSubscribers           *result.Map[string, *ClientEventSubscriber]
	}

	ClientEventSubscriber struct {
		Channel chan *WebsocketClientEvent
		mu      sync.RWMutex
		closed  bool
	}

	WSConn struct {
		ID       string
		Platform string
		Conn     *websocket.Conn
		writeMu  sync.Mutex
	}

	WSEvent struct {
		Type    string      `json:"type"`
		Payload interface{} `json:"payload"`
	}
)

// NewWSEventManager creates a new WSEventManager instance for App.
func NewWSEventManager(logger *zerolog.Logger) *WSEventManager {
	ret := &WSEventManager{
		Logger:                             logger,
		Conns:                              make([]*WSConn, 0),
		clientEventSubscribers:             result.NewMap[string, *ClientEventSubscriber](),
		clientNativePlayerEventSubscribers: result.NewMap[string, *ClientEventSubscriber](),
		clientVideoCoreEventSubscribers:    result.NewMap[string, *ClientEventSubscriber](),
		clientMpvCoreEventSubscribers:      result.NewMap[string, *ClientEventSubscriber](),
		nakamaEventSubscribers:             result.NewMap[string, *ClientEventSubscriber](),
		playlistEventSubscribers:           result.NewMap[string, *ClientEventSubscriber](),
	}
	GlobalWSEventManager = &GlobalWSEventManagerWrapper{
		WSEventManager: ret,
	}
	return ret
}

// ExitIfNoConnsAsDesktopSidecar monitors the websocket connection as a desktop sidecar.
// It checks for a connection every 5 seconds. If a connection is lost, it starts a countdown a waits for 15 seconds.
// If a connection is not established within 15 seconds, it will exit the app.
func (m *WSEventManager) ExitIfNoConnsAsDesktopSidecar() {
	go func() {
		defer util.HandlePanicInModuleThen("events/ExitIfNoConnsAsDesktopSidecar", func() {})

		m.Logger.Info().Msg("ws: Monitoring connection as desktop sidecar")
		// Create a ticker to check connection every 5 seconds
		ticker := time.NewTicker(5 * time.Second)
		defer ticker.Stop()

		// Track connection loss time
		var connectionLostTime time.Time
		exitTimeout := 10 * time.Second

		for range ticker.C {
			// Check WebSocket connection status
			m.mu.RLock()
			noConns := len(m.Conns) == 0 && m.hasHadConnection
			m.mu.RUnlock()

			if noConns {
				// If not connected and first detection of connection loss
				if connectionLostTime.IsZero() {
					m.Logger.Warn().Msg("ws: No connection detected. Starting countdown...")
					connectionLostTime = time.Now()
				}

				// Check if connection has been lost for more than 15 seconds
				if time.Since(connectionLostTime) > exitTimeout {
					m.Logger.Warn().Msg("ws: No connection detected for 10 seconds. Exiting...")
					os.Exit(1)
				}
			} else {
				// Connection is active, reset connection lost time
				connectionLostTime = time.Time{}
			}
		}
	}()
}

func (m *WSEventManager) AddConn(id string, conn *websocket.Conn, platform ...string) {
	clientPlatform := ""
	if len(platform) > 0 {
		clientPlatform = platform[0]
	}

	m.mu.Lock()
	defer m.mu.Unlock()

	m.hasHadConnection = true
	m.Conns = append(m.Conns, &WSConn{
		ID:       id,
		Platform: clientPlatform,
		Conn:     conn,
	})
}

func (m *WSEventManager) RemoveConn(id string) {
	m.mu.Lock()
	defer m.mu.Unlock()

	for i, conn := range m.Conns {
		if conn.ID == id {
			m.Conns = append(m.Conns[:i], m.Conns[i+1:]...)
			break
		}
	}
}

func writeWSMessage(conn *WSConn, messageType int, data []byte) error {
	conn.writeMu.Lock()
	defer conn.writeMu.Unlock()

	_ = conn.Conn.SetWriteDeadline(time.Now().Add(wsWriteDeadline))
	return conn.Conn.WriteMessage(messageType, data)
}

// SendEvent sends a websocket event to the client.
func (m *WSEventManager) SendEvent(t string, payload interface{}) {
	if t != PlaybackManagerProgressPlaybackState && payload == nil {
		m.Logger.Trace().Str("type", t).Msg("ws: Sending message")
	}

	m.mu.RLock()
	if len(m.Conns) == 0 {
		m.mu.RUnlock()
		return
	}
	conns := make([]*WSConn, len(m.Conns))
	copy(conns, m.Conns)
	m.mu.RUnlock()

	data, err := json.Marshal(WSEvent{
		Type:    t,
		Payload: payload,
	})
	if err != nil {
		return
	}

	for _, conn := range conns {
		if conn == nil || conn.Conn == nil {
			continue
		}
		_ = writeWSMessage(conn, websocket.TextMessage, data)
	}
}

// SendEventTo sends a websocket event to the specified client.
func (m *WSEventManager) SendEventTo(clientId string, t string, payload interface{}, noLog ...bool) {
	m.mu.RLock()
	var targets []*WSConn
	for _, conn := range m.Conns {
		if conn != nil && conn.ID == clientId {
			targets = append(targets, conn)
		}
	}
	m.mu.RUnlock()

	if len(targets) == 0 {
		return
	}

	if t != "pong" && m.Logger.Trace().Enabled() {
		if len(noLog) == 0 || !noLog[0] {
			truncated := spew.Sprint(payload)
			if len(truncated) > 500 {
				truncated = truncated[:500] + "..."
			}
			m.Logger.Trace().Str("to", clientId).Str("type", t).Str("payload", truncated).Msg("ws: Sending message")
		}
	}

	data, err := json.Marshal(WSEvent{
		Type:    t,
		Payload: payload,
	})
	if err != nil {
		return
	}

	for _, conn := range targets {
		if conn.Conn == nil {
			continue
		}
		_ = writeWSMessage(conn, websocket.TextMessage, data)
	}
}

func (m *WSEventManager) SendStringTo(clientId string, s string) {
	m.mu.RLock()
	var targets []*WSConn
	for _, conn := range m.Conns {
		if conn != nil && conn.ID == clientId {
			targets = append(targets, conn)
		}
	}
	m.mu.RUnlock()

	data := []byte(s)
	for _, conn := range targets {
		if conn.Conn == nil {
			continue
		}
		_ = writeWSMessage(conn, websocket.TextMessage, data)
	}
}

func (m *WSEventManager) GetClientIds() []string {
	m.mu.RLock()
	defer m.mu.RUnlock()

	ret := make([]string, 0, len(m.Conns))
	for _, conn := range m.Conns {
		if conn == nil || conn.ID == "" {
			continue
		}
		ret = append(ret, conn.ID)
	}

	return ret
}

func (m *WSEventManager) GetClientPlatform(clientId string) string {
	m.mu.RLock()
	defer m.mu.RUnlock()

	for _, conn := range m.Conns {
		if conn == nil || conn.ID != clientId {
			continue
		}
		return conn.Platform
	}

	return ""
}

func (m *WSEventManager) OnClientEvent(event *WebsocketClientEvent) {
	m.eventMu.RLock()
	defer m.eventMu.RUnlock()

	onEvent := func(key string, subscriber *ClientEventSubscriber) bool {
		go func() {
			defer util.HandlePanicInModuleThen("events/OnClientEvent/clientNativePlayerEventSubscribers", func() {})
			subscriber.mu.RLock()
			defer subscriber.mu.RUnlock()
			if !subscriber.closed {
				select {
				case subscriber.Channel <- event:
				default:
					// Channel is blocked, skip sending
					m.Logger.Warn().Msgf("ws: Client event channel is blocked, event dropped, %v", subscriber)
				}
			}
		}()
		return true
	}

	switch event.Type {
	case NativePlayerEventType:
		m.clientNativePlayerEventSubscribers.Range(onEvent)
	case VideoCoreEventType:
		m.clientVideoCoreEventSubscribers.Range(onEvent)
	case MpvCoreEventType:
		m.clientMpvCoreEventSubscribers.Range(onEvent)
	case NakamaEventType:
		m.nakamaEventSubscribers.Range(onEvent)
	case PlaylistEvent:
		m.playlistEventSubscribers.Range(onEvent)
	default:
		m.clientEventSubscribers.Range(onEvent)
	}
}

func (m *WSEventManager) SubscribeToClientEvents(id string) *ClientEventSubscriber {
	subscriber := &ClientEventSubscriber{
		Channel: make(chan *WebsocketClientEvent, 900),
	}
	m.clientEventSubscribers.Set(id, subscriber)
	return subscriber
}

func (m *WSEventManager) SubscribeToClientNativePlayerEvents(id string) *ClientEventSubscriber {
	subscriber := &ClientEventSubscriber{
		Channel: make(chan *WebsocketClientEvent, 100),
	}
	m.clientNativePlayerEventSubscribers.Set(id, subscriber)
	return subscriber
}

func (m *WSEventManager) SubscribeToClientVideoCoreEvents(id string) *ClientEventSubscriber {
	subscriber := &ClientEventSubscriber{
		Channel: make(chan *WebsocketClientEvent, 100),
	}
	m.clientVideoCoreEventSubscribers.Set(id, subscriber)
	return subscriber
}

func (m *WSEventManager) SubscribeToClientMpvCoreEvents(id string) *ClientEventSubscriber {
	subscriber := &ClientEventSubscriber{
		Channel: make(chan *WebsocketClientEvent, 100),
	}
	m.clientMpvCoreEventSubscribers.Set(id, subscriber)
	return subscriber
}

func (m *WSEventManager) SubscribeToClientNakamaEvents(id string) *ClientEventSubscriber {
	subscriber := &ClientEventSubscriber{
		Channel: make(chan *WebsocketClientEvent, 100),
	}
	m.nakamaEventSubscribers.Set(id, subscriber)
	return subscriber
}

func (m *WSEventManager) SubscribeToClientPlaylistEvents(id string) *ClientEventSubscriber {
	subscriber := &ClientEventSubscriber{
		Channel: make(chan *WebsocketClientEvent, 100),
	}
	m.playlistEventSubscribers.Set(id, subscriber)
	return subscriber
}

func (m *WSEventManager) UnsubscribeFromClientEvents(id string) {
	m.eventMu.Lock()
	defer m.eventMu.Unlock()
	defer func() {
		if r := recover(); r != nil {
			m.Logger.Warn().Msg("ws: Failed to unsubscribe from client events")
		}
	}()
	maps := []*result.Map[string, *ClientEventSubscriber]{
		m.clientEventSubscribers,
		m.clientNativePlayerEventSubscribers,
		m.clientVideoCoreEventSubscribers,
		m.clientMpvCoreEventSubscribers,
		m.nakamaEventSubscribers,
		m.playlistEventSubscribers,
	}
	for _, subscribers := range maps {
		subscriber, ok := subscribers.Pop(id)
		if !ok {
			continue
		}
		subscriber.mu.Lock()
		subscriber.closed = true
		close(subscriber.Channel)
		subscriber.mu.Unlock()
		return
	}
}
