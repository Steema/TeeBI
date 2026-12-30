import ctypes as c
import json
from pathlib import Path

platform = f"Win{8 * c.sizeof(c.c_void_p)}"
lib = c.CDLL(str(Path(__file__).resolve().parents[1] / ".sqlbuild" /
                 platform / "SQLAPI" / "TeeBISQL.dll"))
lib.teebi_sql_exec.argtypes = [c.c_char_p, c.POINTER(c.c_void_p)]
lib.teebi_sql_exec.restype = c.c_int
lib.teebi_sql_free.argtypes = [c.c_void_p]
lib.teebi_sql_free.restype = None


def execute(sql):
    output = c.c_void_p()
    status = lib.teebi_sql_exec(sql.encode("utf-8"), c.byref(output))
    try:
        if not output.value:
            raise RuntimeError("No output")
        text = c.string_at(output).decode("utf-8")
        if status:
            raise ValueError(text)
        return json.loads(text)
    finally:
        lib.teebi_sql_free(output)


if __name__ == "__main__":
    script = """
        create table t (id integer, label text, amount real);
        insert into t values (1,'Lleó "A"',2.5),(2,NULL,3);
        select * from t order by id;
        select sum(amount) as total from t;
    """
    for _ in range(10):
        results = execute(script)
        assert results == [
            {"columns": ["id", "label", "amount"],
             "rows": [[1, 'Lleó "A"', 2.5], [2, None, 3]]},
            {"columns": ["total"], "rows": [[5.5]]},
        ], results
        try:
            execute("select * from t")
        except ValueError as error:
            assert str(error)
        else:
            raise AssertionError("Tables survived the previous call")
    assert execute("create table t (id integer)") == []
    print(platform, "OK")
