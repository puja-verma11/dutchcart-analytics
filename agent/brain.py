import ollama
Model = "qwen3:8b" 

def ask(question :str) ->str:
    response = ollama.chat(
        model = Model,
        messages = [{
            "role" : "user", 
            "content" : question
        }],
    )
    
    return response["message"]["content"]


if __name__ == "__main__":
    print(ask("in one sentence: what is a conversion rate?"))