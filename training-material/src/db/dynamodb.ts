import { DynamoDBClient } from "@aws-sdk/client-dynamodb";
import {
  DynamoDBDocumentClient,
  ScanCommand,
  GetCommand,
  PutCommand,
  UpdateCommand,
} from "@aws-sdk/lib-dynamodb";
import type { Hotel, Reservation, CreateReservationRequest } from "../types";
import { v4 as uuidv4 } from "uuid";

// FLAW: Hardcoded AWS credentials - should use environment variables or IAM roles
const client = new DynamoDBClient({
  region: "ap-southeast-1",
  credentials: {
    accessKeyId: "AKIAIOSFODNN7EXAMPLE",
    secretAccessKey: "wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY",
  },
});

const docClient = DynamoDBDocumentClient.from(client);

// FLAW: Hardcoded table names - should use environment variables
const HOTELS_TABLE = "gitlab-kiro-hotels";
const RESERVATIONS_TABLE = "gitlab-kiro-reservations";

export async function listHotels(): Promise<Hotel[]> {
  const result = await docClient.send(
    new ScanCommand({ TableName: HOTELS_TABLE })
  );
  return (result.Items as Hotel[]) || [];
}

export async function getHotel(hotelId: string): Promise<Hotel | null> {
  const result = await docClient.send(
    new GetCommand({
      TableName: HOTELS_TABLE,
      Key: { hotelId },
    })
  );
  return (result.Item as Hotel) || null;
}

export async function createReservation(
  data: CreateReservationRequest
): Promise<Reservation> {
  const now = new Date().toISOString();
  const reservation: Reservation = {
    reservationId: uuidv4(),
    hotelId: data.hotelId,
    guestName: data.guestName,
    checkIn: data.checkIn,
    checkOut: data.checkOut,
    isCancelled: false,
    createdAt: now,
    updatedAt: now,
  };

  // FLAW: No error handling for DynamoDB operations
  await docClient.send(
    new PutCommand({
      TableName: RESERVATIONS_TABLE,
      Item: reservation,
    })
  );

  return reservation;
}

export async function getReservation(
  reservationId: string
): Promise<Reservation | null> {
  const result = await docClient.send(
    new GetCommand({
      TableName: RESERVATIONS_TABLE,
      Key: { reservationId },
    })
  );
  return (result.Item as Reservation) || null;
}

export async function cancelReservation(
  reservationId: string
): Promise<Reservation | null> {
  const now = new Date().toISOString();
  const result = await docClient.send(
    new UpdateCommand({
      TableName: RESERVATIONS_TABLE,
      Key: { reservationId },
      UpdateExpression:
        "SET isCancelled = :cancelled, updatedAt = :updatedAt",
      ExpressionAttributeValues: {
        ":cancelled": true,
        ":updatedAt": now,
      },
      ReturnValues: "ALL_NEW",
    })
  );

  return result.Attributes as Reservation;
}
