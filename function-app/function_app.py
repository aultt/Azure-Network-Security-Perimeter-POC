import json
import logging
import os

import azure.functions as func
from azure.eventhub import EventData, EventHubProducerClient
from azure.identity import DefaultAzureCredential

app = func.FunctionApp()

FQ_NAMESPACE = os.environ["EVENTHUB_FULLY_QUALIFIED_NAMESPACE"]
EVENTHUB_NAME = os.environ["EVENTHUB_NAME"]


@app.function_name(name="produce")
@app.route(route="produce", auth_level=func.AuthLevel.FUNCTION)
def produce(req: func.HttpRequest) -> func.HttpResponse:
    """HTTP-triggered producer.

    Sends N demo events to the Event Hub over the private endpoint using the
    Function App's user-assigned managed identity (no connection strings).
    Call: POST /api/produce?count=5
    """
    try:
        count = int(req.params.get("count", "1"))
    except ValueError:
        count = 1
    count = max(1, min(count, 100))

    credential = DefaultAzureCredential()
    producer = EventHubProducerClient(
        fully_qualified_namespace=FQ_NAMESPACE,
        eventhub_name=EVENTHUB_NAME,
        credential=credential,
    )

    with producer:
        batch = producer.create_batch()
        for i in range(count):
            batch.add(EventData(json.dumps({"index": i, "source": "nsp-poc"})))
        producer.send_batch(batch)

    logging.info("Sent %d event(s) to %s/%s", count, FQ_NAMESPACE, EVENTHUB_NAME)
    return func.HttpResponse(
        json.dumps({"sent": count, "namespace": FQ_NAMESPACE, "eventhub": EVENTHUB_NAME}),
        mimetype="application/json",
        status_code=200,
    )


@app.function_name(name="consume")
@app.event_hub_message_trigger(
    arg_name="events",
    event_hub_name="%EVENTHUB_NAME%",
    connection="EventHubConnection",
    consumer_group="%EVENTHUB_CONSUMER_GROUP%",
    cardinality=func.Cardinality.MANY,
)
def consume(events: func.EventHubEvent) -> None:
    """Event Hub-triggered consumer.

    Uses the identity-based "EventHubConnection__*" app settings. Logged
    lines reach Log Analytics through the FunctionAppLogs diagnostic setting.
    """
    if not isinstance(events, list):
        events = [events]
    for event in events:
        body = event.get_body().decode("utf-8")
        logging.info("Consumed event: %s", body)
