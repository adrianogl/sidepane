enum AudioJitterOutput<Frame> {
    case waiting
    case frame(Frame)
    case missing
}
