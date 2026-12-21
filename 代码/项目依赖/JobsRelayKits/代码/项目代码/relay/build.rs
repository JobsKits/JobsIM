fn main() {
    println!("cargo:rerun-if-changed=Native/Frames.cpp");
    cc::Build::new()
        .cpp(true)
        .std("c++17")
        .file("Native/Frames.cpp")
        .compile("jrk_frames");
}
