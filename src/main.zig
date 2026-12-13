const std = @import("std");
const Io = std.Io;

pub fn main(init: std.process.Init) !void {
    var input_buf: [1024]u8 = undefined;
    var output_buf: [1024]u8 = undefined;
    var reader = std.Io.File.stdin().reader(init.io, &input_buf);
    var writer = std.Io.File.stdout().writerStreaming(init.io, &output_buf);

    while (true) {
        try std.Io.File.stdout().writeStreamingAll(init.io, "$ ");
        const line = try reader.interface.takeDelimiter('\n');
        if (line) |input| {
            if (input.len != 0) {
                try writer.interface.print("{s}\n", .{input});
                try writer.interface.flush();
            }
        } else {
            break;
        }
    }
}

test "一行を表示する" {
    const io = std.testing.io;
    const allocator = std.testing.allocator;

    // ビルド済みの実行ファイルを子プロセスとして起動
    var child = try std.process.spawn(io, .{
        .argv = &.{"./zig-out/bin/tiny_shell"},
        .stdin = .pipe,
        .stdout = .pipe,
    });
    defer child.kill(io);

    // テスト側（親）が持つパイプの書き込み口
    // 子プロセスの標準入力につながっている
    const child_stdin = child.stdin.?;
    try child_stdin.writeStreamingAll(io, "hello\n");

    // 閉じると、シェル側は残っている入力を読み終えた後にEOFを受け取る
    child_stdin.close(io);
    child.stdin = null;

    // 子プロセスが標準出力に書いた内容を、テスト側で読む準備
    var buf: [1024]u8 = undefined;
    const child_stdout = child.stdout.?;
    var reader = child_stdout.readerStreaming(io, &buf);

    // readerに残っているデータを終わりまで読み、その結果を保存するメモリを確保して返す
    const output = try reader.interface.allocRemaining(
        allocator,
        .limited(4096),
    );
    defer allocator.free(output);

    const term = try child.wait(io);
    try std.testing.expect(term.success());

    try std.testing.expectEqualStrings("$ hello\n$ ", output);
}
