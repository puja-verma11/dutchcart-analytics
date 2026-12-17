from pathlib import Path
import yaml

SEMANTIC_FILE = Path(__file__).parent.parent / "dutchcart" / "models" / "marts"/ "_semantic.yml"


def load_metrics() -> list[dict]:
    """
    Load metrics from the semantic.yml file and return them as a dictionary.
    
    Returns:
        dict: A dictionary containing the metrics defined in the semantic.yml file.
    """
    with open(SEMANTIC_FILE, "r") as f:
        semantic_data = yaml.safe_load(f)
    
    menu = []
    for metric in semantic_data.get("metrics", []):
        menu.append({
            "name": metric["name"],
            "description": metric.get("description", metric.get("label", "")),
        })

    return menu


if __name__ == "__main__":
    for item in load_metrics():
        print(f"{item['name']:20} {item['description']}")
    print(f"\nTotal: {len(load_metrics())} metrics")