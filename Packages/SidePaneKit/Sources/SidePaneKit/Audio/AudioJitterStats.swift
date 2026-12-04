struct AudioJitterStats: Equatable {
    var received = 0
    var late = 0
    var concealed = 0
    var skipped = 0
    var underruns = 0
}
