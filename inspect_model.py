import tensorflow as tf
import sys

def main():
    model_path = 'assets/model/model.tflite'
    try:
        interpreter = tf.lite.Interpreter(model_path=model_path)
        interpreter.allocate_tensors()
        
        input_details = interpreter.get_input_details()
        output_details = interpreter.get_output_details()
        
        print("=== INPUT DETAILS ===")
        for i, input_detail in enumerate(input_details):
            print(f"Input {i}: shape={input_detail['shape']}, dtype={input_detail['dtype']}")
            
        print("\n=== OUTPUT DETAILS ===")
        for i, output_detail in enumerate(output_details):
            print(f"Output {i}: shape={output_detail['shape']}, dtype={output_detail['dtype']}")
            
    except Exception as e:
        print(f"Error: {e}")

if __name__ == '__main__':
    main()
