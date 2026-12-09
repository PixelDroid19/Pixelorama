# Tests

The tests use [gdUnit4](https://github.com/MikeSchulze/gdUnit4) and run inside Pixelorama itself,
so that they can use its autoloads, canvas and timeline. Every test opens a project of its own.

## Running them

```
GODOT_BIN=/path/to/godot test/run_tests.sh                       # every suite
GODOT_BIN=/path/to/godot test/run_tests.sh -a res://test/pxo_file_test.gd
GODOT_BIN=/path/to/godot test/run_tests.sh -a res://test -c      # do not stop at the first failure
```

Any gdUnit4 command line option can be given. The script needs `xvfb-run`: the tests run on a
virtual screen, because they read what the canvas draws, which needs a real renderer. They use their
own user data and settings, so they do not touch yours.

The exit code is 0 when every test passes. Reports are written to `reports/` as JUnit XML
(`results.xml`) and HTML (`index.html`).

## Writing a test

Add a `*_test.gd` file to `test/` that extends `GdUnitTestSuite`. Open a project with
`Fixture.open()` in `before_test()` and close it with `Fixture.close()` in `after_test()`
(`test/helpers/project_fixture.gd`). Send the input of a mouse or a keyboard with
`test/helpers/mouse.gd`. Check behaviour that a user can see, with the expected values written in
the test.
