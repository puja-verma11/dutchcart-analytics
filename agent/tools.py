import os
import subprocess 
from pathlib import Path

dbt_dir = Path(__file__).parent.parent / "dutchcart"


def run_metric(metric:str , group_by:str, dbt_dir:Path=dbt_dir):
    """
    Run a dbt metric and return the result as a pandas DataFrame.
    
    Args:
        metric (str): The name of the metric to run.
        group_by (str): The column to group by.
        dbt_dir (Path): The path to the dbt project directory."""
    
    cmd = ["mf", "query", "--metrics" , metric, "--group-by", group_by]
    env = os.environ.copy()
    env["DBT_PROJECT_DIR"] = str(Path.home() / dbt_dir)
    result = subprocess.run(cmd, cwd = dbt_dir, env=env, capture_output=True, text=True)
    
    if result.returncode != 0:
        return "Error :" + result.stderr
    return result.stdout


if __name__ == "__main__":
    print(run_metric("conversion_rate", "session__device"))
    
    
    
    
def list_dimensions(metric: str) -> list[str]:
    """Return the group-by options MetricFlow allows for one metric."""
    cmd = ["mf", "list", "???", "--metrics", metric]

    env = os.environ.copy()
    env["DBT_PROFILES_DIR"] = str(Path.home() / ".dbt")

    result = subprocess.run(cmd, cwd=dbt_dir, env=env, capture_output=True, text=True)

    dims = []
    for line in result.stdout.splitlines():
        if line.startswith(""):              # each dimension line starts with a bullet
            dims.append(line.replace("• ", "").strip())
    return dims


if __name__ == "__main__":
    print(run_metric("conversion_rate", "session__device"))
    print(list_dimensions("roas"))



    