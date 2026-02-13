workspace "Argus Smart Environment" "Architecture definition for Argus" {

    model {
        # -----------------------------------------------------------------------
        # Actors (Person)
        # -----------------------------------------------------------------------
        resident = person "Resident" "A user living in the smart environment."
        admin = person "Administrator" "Technical user managing the system configuration and monitoring."

        # -----------------------------------------------------------------------
        # External Systems
        # -----------------------------------------------------------------------
        tuyaCloud = softwareSystem "IoT Vendor Cloud" "External IoT cloud provider managing device connectivity."
        smartDevice = softwareSystem "Smart Devices" "Sensors and actuators (Lights, Thermostats, etc.)" {
            tags "Physical Device"
        }
        ipCamera = softwareSystem "IP Cameras" "Cameras streaming video via RTSP/WebRTC." {
            tags "Physical Device"
        }

        # -----------------------------------------------------------------------
        # The Argus System
        # -----------------------------------------------------------------------
        argus = softwareSystem "Argus System" "Context-aware solution for Smart Environments." {

            # Group 1: Data & Infrastructure
            group "Data & Infrastructure" {
                mosquitto = container "MQTT Broker" "Eclipse Mosquitto. Central event bus." "MQTT" "Infrastructure"
                mongo = container "MongoDB" "Stores logs, user profiles, and event history." "NoSQL" "Database"
                redis = container "Redis" "Session management and real-time sync." "In-Memory" "Database"
                minio = container "MinIO" "Stores ML models, images, and binary artifacts." "S3 Compatible" "Database"
                mariadb = container "MariaDB" "Stores orchestration metadata and relational data." "SQL" "Database"
            }

            # Group 2: Presentation Layer
            group "Presentation Layer" {
                chatbotApp = container "Chatbot App" "Mobile/Web interface for users." "Flutter, Dart" "Mobile"
                mgmtUi = container "Management Interface UI" "Dashboards for telemetry and CRUD operations." "Python, Flask"
            }

            # Group 3: Core Services
            group "Core Services" {
                orchestrator = container "Orchestrator & Monitoring" "Manages resources, health checks, and routes requests to ML services." "Python, FastAPI" {
                    description "Acts as the Load Balancer for Vision and RecSys."
                }
                iotAdapter = container "IoT Adapter" "Normalizes data formats between Tuya and internal JSON schema." "Python"
                chatbotBackend = container "Chatbot Backend" "Handles auth, NLU, and dialog processing." "Python, Flask"
                mgmtBackend = container "Storage Service API" "Backend for management operations." "Python, FastAPI"
            }

            # Group 4: Intelligence Layer (Scalable)
            group "Intelligence Layer" {
                recSys = container "Recommendation System" "Performs incremental training and predicts device actions." "Python, PyTorch" {
                    tags "Scaled Instance"
                    description "Multiple instances available for load balancing."
                }
                vision = container "Computer Vision" "Detects faces, people, and threats." "Python, YOLO, VGGFace" {
                    tags "Scaled Instance"
                    description "Multiple instances available for load balancing."
                }
                aiAgents = container "AI Agents" "Executes complex reasoning, RAG, and tool usage." "n8n Workflows, LLMs"
            }
        }

        # -----------------------------------------------------------------------
        # Relationships: Context Level
        # -----------------------------------------------------------------------
        resident -> chatbotApp "Controls home and accepts recommendations"
        chatbotApp -> resident "Sends alerts, notifications, and recommendations"
        admin -> mgmtUi "Administers via"
        
        # IoT Flow
        smartDevice -> tuyaCloud "Updates state to"
        tuyaCloud -> smartDevice "Sends commands to"
        tuyaCloud -> iotAdapter "Forwards device events to" "HTTPS/MQTT"
        iotAdapter -> tuyaCloud "Sends control commands to" "HTTPS"

        # Video Flow
        ipCamera -> vision "Streams video (RTSP/WebRTC) directly to"

        # -----------------------------------------------------------------------
        # Relationships: Container Level
        # -----------------------------------------------------------------------

        # -- Infrastructure Connections --
        iotAdapter -> mosquitto "Publishes normalized events"
        mosquitto -> iotAdapter "Subscribes to commands"
        
        orchestrator -> mosquitto "Subscribes to metrics/events"
        orchestrator -> mariadb "Stores node/task state"
        
        chatbotBackend -> mosquitto "Publishes user commands"
        chatbotBackend -> redis "Syncs state"
        chatbotBackend -> mongo "Stores history"
        
        mgmtBackend -> mongo "CRUD Users/Metrics"
        mgmtBackend -> minio "Uploads Models"

        # -- Core to Intelligence (Routing Logic) --
        # The Orchestrator controls the flow to the scaled instances
        orchestrator -> recSys "Routes inference tasks & balances load" "Internal API/RPC"
        orchestrator -> vision "Routes requests & manages lifecycle" "Internal API/RPC"
        
        # -- Intelligence Dependencies --
        recSys -> mosquitto "Publishes recommendations"
        recSys -> minio "Fetches trained models"
        
        vision -> mosquitto "Publishes detection events"
        vision -> minio "Fetches model weights"
        
        aiAgents -> mosquitto "Subscribes to events/Prompts"
        aiAgents -> orchestrator "Requests specific tool executions"
        aiAgents -> mongo "Reads RAG context/logs"

        # -- UI to Backend --
        chatbotApp -> chatbotBackend "API calls" "HTTPS/WebSocket"
        mgmtUi -> mgmtBackend "API calls"
        mgmtUi -> orchestrator "Fetches telemetry"

    }

    views {
        systemContext argus "SystemContext" {
            include *
            autoLayout
        }

        container argus "Containers" {
            include *
            autoLayout
        }

        styles {
            element "Person" {
                background #08427b
                color #ffffff
                shape Person
            }
            element "Software System" {
                background #1168bd
                color #ffffff
            }
            element "Container" {
                background #438dd5
                color #ffffff
            }
            element "Database" {
                shape Cylinder
            }
            element "Infrastructure" {
                shape Pipe
                background #888888
            }
            element "Mobile" {
                shape MobileDeviceLandscape
            }
            element "Scaled Instance" {
                background #2e5d89
                shape RoundedBox
            }
            element "Physical Device" {
                background #999999
                color #ffffff
            }
        }
    }
}
