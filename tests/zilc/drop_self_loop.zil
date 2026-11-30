// EXPECT: double drop: value was already dropped
f0: i32 main() {
  @b0:
    v0: bool = const 1
    v1: BoxMut<i32> = alloc 'heap, i32
    v2: i32 = const 5
    v3: unit = store v1, v2
    jump @b1
  @b1:
    v4: unit = drop v1
    branch v0, @b1, @b2
  @b2:
    v5: i32 = const 0
    ret v5
}
