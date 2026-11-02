# V11 pre-preparation capacity

Before V11 preparation, the actual /dev/shm mount had 39,405,809,664 bytes
free, persistent storage had 77,826,514,944 bytes free, and MemAvailable was
57,637,613,568 bytes. The retained V9 final and qualification roots occupied
2,625,544,192 and 963,026,944 allocated bytes. The verified V10 RAM copies
were released after archive comparison and restored replay; their archives and
receipts remain. The previous conservative preparation requirement was
21,212,949,494 tmpfs bytes. These are transient observations; renewed scoped
checks are required after preparation and before any final launch.
