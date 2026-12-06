//! Measure a child command with a monotonic clock, preserving its exit status.
use std::{env, fs, io, process::{Command, ExitCode}, time::Instant};

fn run() -> io::Result<ExitCode> {
    let mut args = env::args_os().skip(1);
    let output = args.next().ok_or_else(|| io::Error::new(io::ErrorKind::InvalidInput, "missing elapsed-ns output path"))?;
    let program = args.next().ok_or_else(|| io::Error::new(io::ErrorKind::InvalidInput, "missing command"))?;
    let mut child = Command::new(program);
    child.args(args);
    let start = Instant::now();
    let status = child.status()?;
    let ns = start.elapsed().as_nanos();
    fs::write(output, format!("{ns}\n"))?;
    Ok(if status.success() { ExitCode::SUCCESS } else {
        ExitCode::from(status.code().and_then(|n| u8::try_from(n).ok()).unwrap_or(1))
    })
}

fn main() -> ExitCode {
    match run() {
        Ok(status) => status,
        Err(err) => { eprintln!("ravex-timer: {err}"); ExitCode::FAILURE }
    }
}
