workspace "Argus - RecSys Subsystem" "Detailed Component Architecture of the Recommendation Engine" {

    model {
        # -----------------------------------------------------------------------
        # External dependencies (Context/Container level mocks)
        # -----------------------------------------------------------------------
        mosquitto = softwareSystem "Message Broker" "MQTT Broker handling event streams." "Infrastructure"

        # -----------------------------------------------------------------------
        # The RecSys Container
        # -----------------------------------------------------------------------
        argus = softwareSystem "Argus System" {
            
            recsys = container "Recommendation System" "Predicts device actions based on historical events." "Python" {

                # Group 1: Feature Engineering & Pre-processing
                # Corresponds to dashed box (1) in the figure
                group "Phase 1: Data Transformation & Featurization" {
                    
                    tabularModeler = component "Tabular Modeler" "Converts raw JSON events into structured tabular rows." "Pandas/Python"
                    
                    deviceClassifier = component "Device Classifier" "Tags devices as 'Sensor' (input) or 'Actuator' (target)." "Python"
                    
                    temporalTransformer = component "Temporal Transformer" "Enriches data with time-steps, lags, and time-of-day features." "Python"
                }

                # Group 2: Windowing & Training
                # Corresponds to dashed box (2) in the figure
                group "Phase 2: Windowing & Training" {
                    
                    windowManager = component "Dynamic Window Builder" "Builds data windows (Xt) based on event density or time boundaries." "Python"
                    
                    incrementalTrainer = component "Incremental Trainer" "Updates the model with the latest window without retraining from scratch." "PyTorch/Scikit-learn"
                }

                # Data Persistence
                modelRepo = component "Model Repository" "Stores the state of trained incremental models." "File System / MinIO" "Database"

                # Group 3: Inference
                # Corresponds to dashed box (3) in the figure
                group "Phase 3: Inference" {
                    predictor = component "Prediction Engine" "Uses the latest model state to infer next actuator actions (Yt)." "Python"
                }

            }
        }

        # -----------------------------------------------------------------------
        # Relationships
        # -----------------------------------------------------------------------

        # Ingress Flow
        mosquitto -> tabularModeler "Sends raw sensor/actuator events" "MQTT Subscribe"
        
        # Phase 1 Internal Flow
        tabularModeler -> deviceClassifier "Passes structured records"
        deviceClassifier -> temporalTransformer "Passes classified records"
        
        # Transition to Phase 2
        temporalTransformer -> windowManager "Sends enriched time-series data"

        # Phase 2 Internal Flow
        windowManager -> incrementalTrainer "Provides training window (Xt)"
        incrementalTrainer -> modelRepo "Persists updated model weights"

        # Phase 3 (Inference) Flow
        # The figure implies the window manager provides context for prediction, 
        # or the predictor uses the most recent state.
        windowManager -> predictor "Provides recent context for inference"
        modelRepo -> predictor "Loads latest model state"
        
        # Egress Flow (Closing the loop)
        predictor -> mosquitto "Publishes recommended actions (Yt)" "MQTT Publish"
    }

    views {
        component recsys "RecSys_Components" "Component diagram for the Recommendation System" {
            include *
            autoLayout lr
        }

        styles {
            element "Component" {
                background #85bbf0
                color #000000
                shape RoundedBox
            }
            element "Database" {
                shape Cylinder
                background #438dd5
            }
            element "Infrastructure" {
                shape Pipe
                background #888888
                color #ffffff
            }
            element "Software System" {
                background #1168bd
                color #ffffff
            }
        }
    }
}
