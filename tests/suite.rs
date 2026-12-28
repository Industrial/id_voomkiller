//! The integration suites, Voltaic like the rest: `tests/vlt/*.vlt`, compiled by `build.rs`.

macro_rules! voltaic {
    ($($name:ident),*) => {$(
        mod $name {
            include!(concat!(env!("OUT_DIR"), "/tests/", stringify!($name), ".rs"));
        }
    )*};
}

voltaic!(binary);
